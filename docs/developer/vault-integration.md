# HashiCorp Vault Integration

Centralized secrets management for the bld and sys profiles

## Overview

Vault holds every service password in the stack. Nothing is hardcoded in compose files or `.env`.

- **Service passwords** (PostgreSQL, Open WebUI, pgAdmin, Grafana) are generated once by `vault init` and stored in the Vault KV engine.
- **Bootstrap agents** -- one-shot containers named `vault-agent-<service>-bootstrap` -- read those passwords from Vault at stack start and write them into the shared `aixcl-vault-secrets` volume, then exit. `stack status` reports them as healthy one-shots.
- **Services** read their password from that volume (mounted at `/run/secrets`) when they start.
- **Dynamic database credentials** are short-lived PostgreSQL users issued on request by the Vault database secrets engine, for operators and tools that need temporary access (`./aixcl vault credentials`).

Vault runs in **production server mode** with file-based persistent storage. Secrets survive container restarts. Unseal keys are GPG-encrypted and stored in `.security/` (gitignored).

## Architecture

```
  vault init (first start)             stack start (every start)
  +------------------------+           +-----------------------------+
  | generate passwords     |           | bootstrap agents (one-shot) |
  | -> Vault KV            |---------->| read KV, write files to the |
  | configure database     |           | aixcl-vault-secrets volume  |
  | secrets engine + roles |           +--------------+--------------+
  +------------------------+                          |
                                                      v
                                       +-----------------------------+
                                       | postgres, open-webui,       |
                                       | pgadmin, grafana,           |
                                       | postgres-exporter read      |
                                       | /run/secrets at start       |
                                       +-----------------------------+

  ./aixcl vault credentials  -> database/creds/aixcl-app (1h TTL)
  ./aixcl vault rotate       -> revoke outstanding dynamic leases
```

## Dynamic Credentials Flow

1. **Request** -> `./aixcl vault credentials` reads `database/creds/aixcl-app`
2. **Vault creates a PostgreSQL user** with a random password and a lease
3. **Use** -> connect with the printed username and password
4. **TTL expires** -> Vault drops the user automatically
5. **Revoke early** -> `./aixcl vault rotate` revokes every outstanding lease

## Quick Start

### 1. Start the Stack

Vault is included in the `sys` profile and auto-initializes during stack startup:

```bash
./aixcl stack start --profile sys
```

On first start, Vault is initialized and unsealed automatically. Unseal keys and the root token are GPG-encrypted to `.security/`.

### 2. Unseal After Restart

After a stack restart, Vault starts sealed. `stack start` auto-unseals using your GPG key. If your GPG key is not cached in the agent, unseal manually:

```bash
./aixcl vault unseal
```

### 3. Verify Status

```bash
./aixcl vault status
./aixcl vault passwords
```

### 4. Test Dynamic Credentials

```bash
# Generate app credentials
./aixcl vault credentials

# Or via Vault CLI directly (requires VAULT_TOKEN set)
vault read database/creds/aixcl-app
```

### 5. View Logs

```bash
./aixcl vault logs
```

## Dynamic Roles

### aixcl-app (Application Credentials)

- **Purpose**: Temporary application-level access for operators and tools
- **Permissions**: USAGE/CREATE on public schema; SELECT, INSERT, UPDATE, DELETE on all tables
- **TTL**: 1 hour
- **Max TTL**: 24 hours
- **Revocation**: `REASSIGN OWNED BY` + `DROP OWNED BY` + `DROP ROLE` -- handles roles that own tables

### aixcl-admin (Maintenance Credentials)

- **Purpose**: Schema migrations, maintenance
- **Permissions**: ALL PRIVILEGES
- **TTL**: 15 minutes
- **Max TTL**: 1 hour

## Unseal Key Management

Vault uses a **5-of-5 Shamir key split with a 3-of-5 unseal threshold**. On first init:

1. `vault operator init` generates 5 key shares and a root token
2. Both are GPG-encrypted with your git signing key and written to `.security/`:
   - `.security/vault-keys.gpg` -- encrypted JSON with all 5 key shares
   - `.security/vault-root-token.gpg` -- encrypted root token
3. Vault is immediately unsealed using shares 1, 2, and 3

The `.security/` directory is gitignored, mode 700, files mode 600.

**Critical**: Loss of all key shares means permanent loss of all Vault data. Back up your GPG private key and `.security/vault-keys.gpg` to a secure offline location.

For full key management guidance see [SECURITY.md -- Vault Unseal Key Management](/SECURITY.md).

## Security Properties

- No passwords in compose files, `.env` or the repository
- Service passwords are generated per installation and readable only from Vault and the secrets volume
- Dynamic credentials expire on their own (1 hour for `aixcl-app`, 15 minutes for `aixcl-admin`) and can be revoked at once
- Every Vault access is logged
- Unseal keys are GPG-encrypted; Vault cannot be read without the operator's key

## Monitoring

### Health Checks

```bash
# Vault seal/unseal status
./aixcl vault status

# Database connection health
./aixcl vault credentials

# View recent logs
./aixcl vault logs 50
```

### Key Metrics

- **Failed authentication**: Watch for brute force attempts
- **Outstanding leases**: Dynamic credentials no longer needed should be revoked (`./aixcl vault rotate`)
- **Audit log growth**: Plan log rotation

## Troubleshooting

### Vault Won't Start / Keeps Shutting Down

The most common cause is expired dynamic leases from a prior session. Vault attempts to revoke them on unseal and shuts down if revocation fails (SQLSTATE 2BP01 -- role owns objects).

**Diagnosis**:
```bash
podman logs vault 2>&1 | grep -E "ERROR|shutdown"
```

**Fix**: Delete stale lease files before unsealing, then drop orphaned postgres roles:
```bash
# Delete stale lease files (vault must be sealed)
podman exec vault rm -rf /vault/file/sys/expire/id/database

# Drop orphaned roles (enable trust auth temporarily if needed)
podman exec postgres psql -U admin -d webui -c \
  'REASSIGN OWNED BY "v-root-..."; DROP OWNED BY "v-root-..."; DROP ROLE "v-root-...";'

# Unseal
./aixcl vault unseal
```

### Vault Sealed After Stack Restart

```bash
./aixcl vault unseal
```

If GPG decryption fails ("Is your GPG key available?"), check:
```bash
gpg --list-secret-keys
```

### Vault Reports "These Unseal Keys Do Not Match This Vault Instance's Data"

`.security/vault-keys.gpg` no longer corresponds to the `aixcl-vault-data`
volume's actual contents -- typically because the volume was reset or
restored independently of the key file (e.g. a manual `podman volume rm`,
or a restored backup that didn't bring its matching keys along). The three
key shares decrypt and submit fine individually, but Vault's own decrypt at
the threshold submission fails with `cipher: message authentication failed`
-- `vault-init.sh` and `vault-unseal.sh` detect that specific signature and
report it directly instead of a generic "still sealed" message (#2051).

This is unrecoverable without the correct key shares. Recovery wipes and
reinitializes Vault:

```bash
# Removing the stale key file triggers vault-init.sh's documented
# split-state self-heal (wipe aixcl-vault-data, fresh operator init)
rm -f .security/vault-keys.gpg .security/vault-root-token.gpg
./aixcl vault init
```

**If PostgreSQL's data volume was kept** (the common case -- only Vault was
reset), Postgres still has the *old* admin password baked into its data
directory, while the fresh Vault init generates a *new* one.
`postgres-secret-entrypoint.sh` reconciles this on every Postgres start: it
runs a temporary socket-only server with local trust auth in a private
directory, sets the admin role's password to the current Vault secret, then
hands off to the normal startup (#2059). No manual step is needed -- restart
Postgres, then any dependent service that already failed to connect:

```bash
./aixcl service restart postgres
./aixcl service restart open-webui
```

### Revoking Dynamic Credentials

```bash
# Revoke every outstanding aixcl-app lease
./aixcl vault rotate

# Inspect leases and role TTLs directly (requires VAULT_TOKEN set)
vault list sys/leases/lookup/database/creds/aixcl-app
vault read database/roles/aixcl-app
```

### Service Can't Connect (postgres auth failed)

The Vault database config may have a stale password. Re-run init to sync:

```bash
./aixcl vault init
```

This always re-POSTs the current PostgreSQL password to the database engine.

### Vault Logs

```bash
# Last 50 lines
./aixcl vault logs 50

# Follow live
podman logs -f vault
```

## Compliance Notes

| Control | Vault implementation |
|---------|----------------------|
| Short-lived credentials | Dynamic database credentials with 1h (app) and 15m (admin) TTLs |
| Audit trail | Vault audit log of every access |
| Secrets out of configuration | Service passwords live only in Vault and the secrets volume |
| Key protection | GPG-encrypted unseal key shares |

## References

- [Vault PostgreSQL Database Secrets Engine](https://developer.hashicorp.com/vault/docs/secrets/databases/postgresql)
- [Vault AppRole Authentication](https://developer.hashicorp.com/vault/docs/auth/approle)
- [Vault KV Secrets Engine](https://developer.hashicorp.com/vault/docs/secrets/kv)
- [SECURITY.md -- Vault Unseal Key Management](/SECURITY.md)

---

**Status**: Production mode (persistent file storage, GPG-encrypted unseal keys)
**Storage**: `aixcl-vault-data` volume (survives container restarts)
**Unseal**: GPG-encrypted key shares in `.security/vault-keys.gpg`

#!/usr/bin/env bash
# Command dispatcher for AIXCL - routes commands to appropriate handlers

function main() {
    if [[ $# -lt 1 ]]; then
        help_menu
        return 0
    fi

    case "$1" in
        service)
            shift
            service "$@"
            ;;
        models)
            shift
            models "$@"
            ;;

        help|--help|-h)
            help_menu
            ;;

        config)
            echo "Error: The 'config' command has been deprecated."
            echo "Use './aixcl engine' instead of './aixcl config engine'."
            echo ""
            echo "Examples:"
            echo "  ./aixcl engine set ollama"
            echo "  ./aixcl engine auto"
            return 1
            ;;
        engine)
            shift
            engine "$@"
            ;;
        utils)
            shift
            utils_cmd "$@"
            ;;
        checks)
            shift
            checks_cmd "$@"
            ;;
        test)
            shift
            test_cmd "$@"
            ;;
        stack)
            shift
            stack_cmd "$@"
            ;;
        vault)
            shift
            cmd_vault "$@"
            ;;
        release)
            shift
            release_cmd "$@"
            ;;
        app)
            shift
            app_cmd "$@"
            ;;
        restart)
            shift
            restart "$@"
            ;;

        *)
            # Non-zero so scripts and CI notice a mistyped command (#2126)
            echo "Error: Unknown command '$1'" >&2
            echo "" >&2
            help_menu >&2
            return 1
            ;;
    esac
}

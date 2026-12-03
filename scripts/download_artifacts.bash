#!/usr/bin/env bash
# Usage:
#   download_artifacts.bash                     Download artifacts from the last run of every active workflow.
#   download_artifacts.bash --list              List the available (active) workflows and exit, without downloading.
#   download_artifacts.bash WORKFLOW_NAME ...   Download artifacts only for the given workflow name(s).
#
# Options:
#   -l, --list   Print the available active workflows and exit (no download).

LIST_ONLY=false

# Parse leading flags (e.g. --list / -l) before treating the rest as workflow names.
POSITIONAL=()
for ARG in "$@"; do
    case "$ARG" in
        -l|--list)
            LIST_ONLY=true
            ;;
        *)
            POSITIONAL+=("$ARG")
            ;;
    esac
done
WORKFLOW_INPUT=("${POSITIONAL[@]}")

# Discover the active workflows (shared by --list and the default no-argument path).
list_active_workflows() {
    # We use mapfile (or readarray) to correctly handle names with spaces
    mapfile -t ACTIVE_WORKFLOWS < <(gh workflow list --json name,state --jq '.[] | select(.state == "active") | .name')
    if [ ${#ACTIVE_WORKFLOWS[@]} -eq 0 ]; then
        echo "No active workflows found in this repository."
        return 1
    fi
    echo "Available active workflows (${#ACTIVE_WORKFLOWS[@]}):"
    local i
    for i in "${!ACTIVE_WORKFLOWS[@]}"; do
        printf '  %d) %s\n' "$((i + 1))" "${ACTIVE_WORKFLOWS[$i]}"
    done
    return 0
}

# --list: show what is available and stop, without downloading anything.
if [ "$LIST_ONLY" = true ]; then
    list_active_workflows
    exit $?
fi

# Decide which workflows to process based on the supplied input values.
if [ "${#WORKFLOW_INPUT[@]}" -gt 0 ]; then
    WORKFLOW_NAMES=("${WORKFLOW_INPUT[@]}")
    echo "${#WORKFLOW_NAMES[@]} workflow(s) requested as input."
else
    # No input values: download the last run of every active workflow.
    if ! list_active_workflows; then
        exit 0
    fi
    WORKFLOW_NAMES=("${ACTIVE_WORKFLOWS[@]}")
fi
echo "------------------------------------------------"
# Iterate over each workflow present in the array
for WORKFLOW_NAME in "${WORKFLOW_NAMES[@]}"; do
    echo "Processing workflow: '$WORKFLOW_NAME'"
    # Retrieve the ID of the last run for the current workflow
    RUN_ID=$(gh run list --workflow="$WORKFLOW_NAME" --limit 1 --json databaseId --jq '.[0].databaseId')
    # If no runs exist or ID is null, skip to the next workflow
    if [ -z "$RUN_ID" ] || [ "$RUN_ID" = "null" ]; then
        echo "-> No recent run found for '$WORKFLOW_NAME'. Skipping."
        echo "------------------------------------------------"
        continue
    fi
    echo "-> Found last Run ID: $RUN_ID"
    echo "-> Downloading artifacts in progress..."
    # Download the artifacts into a dedicated folder for each workflow to avoid overwriting files
    gh run download "$RUN_ID" --dir "artifacts/${WORKFLOW_NAME// /_}"
    echo "-> Completed for '$WORKFLOW_NAME'."
    echo "------------------------------------------------"
done
echo "Procedure completed! All artifacts are in the 'artifacts/' directory."
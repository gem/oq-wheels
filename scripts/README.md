---

# Downloading `.whl` Files Using `download_artifacts.bash`

If you want to download `.whl` files using the `download_artifacts.bash` script, make sure to follow these steps first:

1. **Install GitHub CLI (gh):**
   Before downloading the `.whl` files, you need to install the GitHub CLI (`gh`). Follow the installation instructions from the [GitHub CLI documentation](https://cli.github.com/).

2. **Authenticate with GitHub:**
   After installing `gh`, authenticate using your GitHub credentials:
   ```sh
   gh auth login
   ```

3. **Use the script:**
   Once you are authenticated, you can use the `download_artifacts.bash` script. All downloads are stored in the `artifacts/` directory, in a subfolder per workflow.

   | Command | What it does |
   | ------- | ------------ |
   | `./download_artifacts.bash` | Downloads artifacts from the **last run of every active workflow**. Prints the available workflows first. |
   | `./download_artifacts.bash --list` (or `-l`) | **Lists** the available active workflows and exits, without downloading anything. |
   | `./download_artifacts.bash WORKFLOW_NAME [MORE...]` | Downloads artifacts **only for the named workflow(s)**. |

   ### Examples

   List the workflows you can download (no download happens):
   ```sh
   ./download_artifacts.bash --list
   ```

   Download everything (last run of every active workflow):
   ```sh
   ./download_artifacts.bash
   ```

   Download artifacts for specific workflow(s) by name:
   ```sh
   ./download_artifacts.bash "rasterio wheels for x86_64 and arm64"
   ./download_artifacts.bash "gdal wheels for x86_64 and arm64" "pyproj wheels  for x86_64 and arm64"
   ```

   > Note: workflow names are matched exactly as reported by `gh workflow list`. Use quotes if a name contains spaces.

# How to Find and Copy `.whl` Files Using `find`, `xargs`, and `scp`

If you want to find all `.whl` files in subdirectories and copy them to a remote destination using `find`, `xargs`, and `scp`, follow these steps:

```sh
find /path/to/search -type f -name "*.whl" -exec sh -c 'rsync -av -e "ssh -p 332" "$@" user@remote_host:/path/to/destination/' _ {} +
```

### Explanation:

- `/path/to/search`: Replace with the path where you want to search for `.whl` files.
- `user@remote_host`: Replace with the username and hostname of the remote server where you want to copy the files.
- `/path/to/destination/`: Replace with the destination path on the remote server.

---
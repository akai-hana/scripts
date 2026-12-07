My personal suite of scripts that I use to automate several parts of my workflow.

PENDING: move cruft to deprecated

## VPN wrappers

- `vpn-exec.sh` / `vpn-run.sh` run a command inside the `vpn-ns` network
  namespace **as your user**. They enter the namespace with `doas`, then use
  `su` to drop back to the invoking account so supplementary groups (including
  `wheel`) and the interactive `PATH`/`XAUTHORITY` survive.
- `vpn-root.sh` runs a command inside the namespace as root.

Use the user wrappers for desktop applications such as `opencode`, editors,
git, and builds. Running them through the root wrapper inherits
`HOME=/home/akai` from `doas keepenv` and leaves root-owned `.opencode`,
`.cache`, `.npm`, and `.git` files in your home. Those files break later user
sessions and are why `fix-ownership.sh` exists.

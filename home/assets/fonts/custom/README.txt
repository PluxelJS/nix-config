Add non-nixpkgs font files here, then switch Home Manager with the fonts
feature enabled. Activation replaces ~/.local/share/fonts/custom/ with this
directory and refreshes font caches. Keep unrelated local fonts outside that
managed subtree. Nixpkgs fonts are supplied through the Nix profile.

#!/usr/bin/env python3
"""Evaluate shared profiles without the operator's machine-local module."""

import json
from pathlib import Path
import subprocess
import unittest


REPO = Path(__file__).resolve().parents[1]


class ProfileTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        expr = f'''
          let
            flake = builtins.getFlake {json.dumps("path:" + str(REPO))};
            read = profile: overrides:
              let h = flake.lib.mkHomeConfiguration {{
                inherit profile;
                username = "profile-test";
                homeDirectory = "/home/profile-test";
                extraModules = [ overrides ];
              }}; c = h.config;
              in {{
                name = c.ahdg.deploymentName;
                features = c.ahdg.features;
                editor = c.home.sessionVariables.EDITOR;
                gh = c.home.activation.initializeGhConfig.data;
                helpers = c.programs.git.settings.credential.helper;
                yazi = c.programs.yazi.enable && c.programs.yazi.enableZshIntegration;
                assertions = builtins.all (item: item.assertion) c.assertions;
              }};
            accepts = overrides: (builtins.tryEval ((flake.lib.mkHomeConfiguration {{
              profile = "container";
              username = "profile-test";
              homeDirectory = "/home/profile-test";
              extraModules = [ overrides ];
            }}).activationPackage.drvPath)).success;
          in {{
            desktop = read "desktop" {{}};
            shell = read "shell" {{}};
            container = read "container" {{}};
            minimal = read "shell" {{ ahdg.disabledFeatures = [ "fonts" ]; }};
            fonts = read "container" {{ ahdg.extraFeatures = [ "fonts" ]; }};
            custom = read "desktop" {{ ahdg.disabledFeatures = [ "devRuntime" ]; }};
            invalid = accepts {{ ahdg.extraFeatures = [ "localsend" ]; }};
            conflict = accepts {{ ahdg.extraFeatures = [ "fonts" ]; ahdg.disabledFeatures = [ "fonts" ]; }};
          }}
        '''
        cls.data = json.loads(subprocess.check_output(
            ["nix", "eval", "--impure", "--json", "--expr", expr], text=True))

    def test_presets_match_the_shared_manifest(self):
        profiles = json.loads((REPO / "profiles.json").read_text())
        for name, preset in profiles.items():
            with self.subTest(profile=name):
                result = self.data[name]
                self.assertTrue(result["assertions"])
                self.assertEqual(result["name"], name)
                self.assertEqual(sorted(key for key, enabled in result["features"].items() if enabled),
                                 sorted(preset["features"]))

    def test_cli_profiles_have_working_editor_and_yazi_integration(self):
        for profile in ("shell", "container"):
            result = self.data[profile]
            self.assertEqual(result["editor"], "micro")
            self.assertIn("config set editor micro", result["gh"])
            self.assertTrue(result["yazi"])
            self.assertTrue(result["helpers"][-1].endswith(" -device"))

    def test_feature_overrides_resolve_deployment_names(self):
        self.assertEqual(self.data["minimal"]["name"], "shell-minimal")
        self.assertEqual(self.data["fonts"]["name"], "container-fonts")
        self.assertEqual(self.data["custom"]["name"], "desktop-custom")
        self.assertFalse(self.data["custom"]["features"]["devRuntime"])

    def test_invalid_feature_dependencies_and_conflicts_fail_assertions(self):
        self.assertFalse(self.data["invalid"])
        self.assertFalse(self.data["conflict"])


if __name__ == "__main__":
    unittest.main()

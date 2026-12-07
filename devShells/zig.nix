{
  perSystem =
    { config, pkgs, ... }:
    {
      devShells.zig = pkgs.mkShell {
        name = "AoC-zig";
        inputsFrom = [ config.devShells.base ];

        packages = with pkgs; [
          zig
          zls

          # Some of the solutions may require z3
          z3
        ];
      };
    };
}

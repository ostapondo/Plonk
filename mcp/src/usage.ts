import { BASE } from "./api.js";

export const USAGE = `plonk — drive the Plonk menu bar app from a shell

  plonk state [--json]              screens, windows, zone sets, workspaces
  plonk snap <app> <zone>           drop a window into a zone, by number or name
  plonk workspaces                  list saved workspaces
  plonk workspaces delete <name>    delete one
  plonk workspaces rename <old> <new>
  plonk launch <name> [--screen N]  launch one
  plonk save <name>                 save the desktop as one
  plonk zones [--screen N] <set>    assign a zone set to a monitor
  plonk zones save <name> <zones-json> [--screen N] [--gap N]
  plonk zones delete <name>         delete a custom zone set
  plonk update [state|check|install]
  plonk awake off
  plonk awake on [--minutes N] [--until HH:MM] [--pid N]
  plonk awake while <command...>    stay awake until that command exits
  plonk measure [X Y] [--screen N] [--tolerance N]   measure at that point
  plonk text [--mode region|window|screen] [--path FILE]
  plonk shot [--mode region|window|screen] [--path FILE]

Everything talks to ${BASE}; Plonk.app has to be running.`;

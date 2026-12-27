# Agent rules — mcp/

Rules for the MCP server package. Repo-wide rules live in `../AGENTS.md`.

## Code mode

By default the server offers three tools: `run_code`, `search_api` and
`install_update`. Everything in `src/tools/*.ts` becomes a function that a script
calls inside `run_code`; `--tools` offers the same declarations one tool each.

- The list a client loads has a size limit in `test/codemode-tools.test.js`. The
  `run_code` description carries signatures only; what a function does is in its own
  description, which `search_api` returns.
- A new tool needs an entry in `src/codemode/returns.ts`, or a script cannot know
  what it gets back.
- Something that quits the app, or that a user should be asked about by name,
  goes in `DIRECT` in `src/codemode/tools.ts` and stays out of scripts.
- The sandbox gets JSON strings and host functions, never an object of ours.
  Do not add `fetch`, files, timers or modules to it, and do not swap it for
  `node:vm`, which is not a security boundary. A new global needs a line in the
  test that lists what must not be reachable.

## Tool descriptions are product surface

The description strings in `src/tools/*.ts` are what AI agents read when
deciding which tool to call — and MCP directories score them (Glama rates
every tool across purpose clarity, usage guidance, behavioral transparency,
parameter semantics; the *worst* tool sets the floor of the whole server's
score). Treat them like published API docs:

- Every tool description answers four things: what it does, when to pick it
  over neighboring tools, how it behaves (side effects, timing, failure
  reporting), and what it returns.
- Every parameter that is not self-evident gets `.describe()` with units,
  ranges, defaults, and coordinate origin. Frames are fractions 0..1 with
  origin TOP-LEFT — spell that out wherever a frame or point appears.
- A concrete example beats prose: `{x:0,y:0,w:0.5,h:1}` is the left half.
- Deprecated aliases get full descriptions too. "Deprecated alias of X" alone
  scores as the server's worst tool; describe the behavior and point new
  integrations at the replacement.
- Descriptions only take effect for users and directories after an npm
  release, so a description fix warrants a version bump.

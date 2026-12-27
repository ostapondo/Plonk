// What a script may use, and what the two sides of a sandbox say to each other.
export interface Limits {
  /** Time spent running code, not time spent waiting for Plonk or the user. */
  cpuMs: number;
  /** WebAssembly pages, 64 KB each. */
  memoryPages: number;
  calls: number;
  argumentChars: number;
  resultChars: number;
  errorChars: number;
  logChars: number;
}

export const LIMITS: Limits = {
  cpuMs: 2_000,
  memoryPages: 1_024,
  calls: 100,
  argumentChars: 256_000,
  // About 6,000 tokens. Past that a script should be returning less.
  resultChars: 24_000,
  errorChars: 2_000,
  logChars: 8_000,
};

export interface Outcome {
  /** What the script returned; absent when it returned nothing. */
  json?: string;
  error?: string;
  logs: string[];
  /** Every call Plonk refused, whether or not the script noticed. */
  refused: string[];
  /** One of those failed where nothing in the script could have dealt with it. */
  unawaited: boolean;
}

export interface Start {
  code: string;
  names: string[];
  limits: Limits;
}
export interface Reply {
  id: number;
  json?: string;
  error?: string;
}
/** `waiting` says how many replies had been dealt with when it went idle. */
export type FromEngine = { call: number; name: string; args: string } | { waiting: number } | { outcome: Outcome };

export const tooLong = (limits: Limits): string =>
  `stopped after ${limits.cpuMs / 1000}s of computing; is there an endless loop?`;

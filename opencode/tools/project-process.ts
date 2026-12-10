import { spawn } from "node:child_process";

/**
 * Runs a command on the machine that holds its working directory.
 *
 * The remote-opencode Brain runs OpenCode under Node and keeps each Project's files on a separate
 * Sandbox machine. Its plugin loader resolves `@remote-opencode/sandbox` to a routed module, so a
 * command whose cwd is a Project directory runs on that Project's Sandbox. Stock OpenCode (the
 * compiled Bun binary on the Mac) has no such module, and the command runs here.
 */

export type ProcessResult = {
  readonly code: number;
  readonly stdout: string;
  readonly stderr: string;
};

export type ProcessOptions = {
  readonly cwd: string;
  readonly stdin?: string;
  readonly signal?: AbortSignal;
};

type Runner = (argv: readonly string[], options: ProcessOptions) => Promise<ProcessResult>;

/** The part of the Brain's routed `@remote-opencode/sandbox` module these plugins use. */
type SandboxModule = {
  readonly sandbox: (directory: string) => {
    readonly run: (
      command: readonly string[],
      options: { readonly stdin?: string; readonly signal?: AbortSignal },
    ) => Promise<ProcessResult>;
  };
};

// Held in a variable so bundlers and type checkers don't try to resolve it.
const SANDBOX_MODULE = "@remote-opencode/sandbox";

/** Exit code for a missing command or cwd, as the Sandbox module reports it. */
const NOT_FOUND = 127;

const runLocal: Runner = (argv, options) =>
  new Promise((resolve, reject) => {
    const [program, ...args] = argv;
    if (program === undefined) {
      reject(new TypeError("A command needs a program"));
      return;
    }
    const child = spawn(program, args, {
      cwd: options.cwd,
      signal: options.signal,
      stdio: [options.stdin === undefined ? "ignore" : "pipe", "pipe", "pipe"],
    });
    const stdout: Buffer[] = [];
    const stderr: Buffer[] = [];
    child.stdout?.on("data", (chunk: Buffer) => stdout.push(chunk));
    child.stderr?.on("data", (chunk: Buffer) => stderr.push(chunk));
    if (options.stdin !== undefined) child.stdin?.end(options.stdin);
    child.once("error", (error: NodeJS.ErrnoException) => {
      // A missing program or cwd is an exit code, as on a Sandbox, not a thrown error.
      if (error.code === "ENOENT") resolve({ code: NOT_FOUND, stdout: "", stderr: error.message });
      else reject(error);
    });
    child.once("close", (code, signal) =>
      resolve({
        code: code ?? (signal ? 128 : 1),
        stdout: Buffer.concat(stdout).toString("utf8"),
        stderr: Buffer.concat(stderr).toString("utf8"),
      }),
    );
  });

async function loadRunner(): Promise<Runner> {
  // Bun can install a missing bare specifier from npm, and nobody owns that npm scope, so the
  // routed module is only looked up under Node, where a missing module just fails to import.
  if ("bun" in process.versions) return runLocal;
  try {
    // SAFETY: on the Brain this specifier resolves to brain/src/sandbox-module.ts, whose `sandbox`
    // export returns a handle with this `run`; anywhere else the import fails and is caught below.
    const routed = (await import(SANDBOX_MODULE)) as SandboxModule;
    return (argv, options) =>
      routed.sandbox(options.cwd).run(argv, { stdin: options.stdin, signal: options.signal });
  } catch {
    return runLocal;
  }
}

let runner: Promise<Runner> | undefined;

export function runProcess(argv: readonly string[], options: ProcessOptions): Promise<ProcessResult> {
  runner ??= loadRunner();
  return runner.then((run) => run(argv, options));
}

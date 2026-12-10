import { mkdtemp, realpath, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";

import { describe, expect, test } from "bun:test";
import { runProcess } from "./project-process.ts";

describe("runProcess outside the Brain", () => {
  test("runs in the given cwd and feeds stdin", async () => {
    const dir = await realpath(await mkdtemp(join(tmpdir(), "project-process-")));
    try {
      expect(await runProcess(["pwd"], { cwd: dir })).toEqual({ code: 0, stdout: `${dir}\n`, stderr: "" });
      expect((await runProcess(["cat"], { cwd: dir, stdin: "snippet" })).stdout).toBe("snippet");
      expect((await runProcess(["sh", "-c", "echo oops >&2; exit 3"], { cwd: dir })).code).toBe(3);
    } finally {
      await rm(dir, { recursive: true, force: true });
    }
  });

  test("a missing program or cwd exits 127, as on a Sandbox", async () => {
    expect((await runProcess(["definitely-not-a-command-xyz"], { cwd: tmpdir() })).code).toBe(127);
    expect((await runProcess(["pwd"], { cwd: join(tmpdir(), "missing-dir-xyz") })).code).toBe(127);
  });
});

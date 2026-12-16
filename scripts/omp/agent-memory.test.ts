// =================================================================================================
// OMP Agent Memory Extension Tests
// =================================================================================================

import { expect, test } from 'bun:test';

import extension from './agent-memory.ts';

const agentMemory = '@agentMemory@';

type Handler = (event: unknown, ctx: unknown) => Promise<void>;

function setup(
  execImpl: (command: string, args: string[]) => Promise<{ code?: number; stdout: string }>,
) {
  const handlers = new Map<string, Handler>();
  const calls: string[][] = [];
  const notifications: Array<[string, string]> = [];

  const pi = {
    on(event: string, handler: Handler) {
      handlers.set(event, handler);
    },
    async exec(command: string, args: string[]) {
      calls.push([command, ...args]);
      const result = await execImpl(command, args);
      return { code: 0, ...result };
    },
  };

  extension(pi as never);

  const emit = async (event: string, ctx: unknown) => {
    const handler = handlers.get(event);
    expect(handler).toBeDefined();
    await handler!({}, ctx);
  };

  return {
    emit,
    calls,
    notifications,
    mkCtx: (hasUI: boolean) => ({
      cwd: '/home/u/src/app',
      hasUI,
      ui: {
        notify(message: string, level: string) {
          notifications.push([message, level]);
        },
      },
    }),
  };
}

test('session_start notifies UI when agent-memory emits a nudge', async () => {
  const { emit, calls, notifications, mkCtx } = setup(async () => ({
    stdout: 'Memory consolidation is due.\n',
  }));

  await emit('session_start', mkCtx(true));

  expect(calls).toEqual([
    [agentMemory, '--cwd', '/home/u/src/app', 'hook', 'omp', '--event', 'session-start'],
  ]);
  expect(notifications).toEqual([['Memory consolidation is due.', 'info']]);
});

const skipCases = [
  {
    name: 'headless context',
    hasUI: false,
    result: { stdout: 'Memory consolidation is due.\n' },
  },
  {
    name: 'empty output',
    hasUI: true,
    result: { stdout: '   \n' },
  },
  {
    name: 'non-zero exit',
    hasUI: true,
    result: { code: 1, stdout: 'unexpected output\n' },
  },
];

test.each(skipCases)('session_start skips notification on $name', async (item) => {
  const { emit, calls, notifications, mkCtx } = setup(async () => item.result);

  await emit('session_start', mkCtx(item.hasUI));

  expect(calls).toEqual([
    [agentMemory, '--cwd', '/home/u/src/app', 'hook', 'omp', '--event', 'session-start'],
  ]);
  expect(notifications).toEqual([]);
});

test('session_shutdown records session-end', async () => {
  const { emit, calls, mkCtx } = setup(async () => ({ stdout: '' }));

  await emit('session_shutdown', mkCtx(true));

  expect(calls).toEqual([
    [agentMemory, '--cwd', '/home/u/src/app', 'hook', 'omp', '--event', 'session-end'],
  ]);
});

test('hook failures are swallowed on start and shutdown', async () => {
  const { emit, notifications, mkCtx } = setup(async () => {
    throw new Error('binary missing');
  });

  await expect(emit('session_start', mkCtx(true))).resolves.toBeUndefined();
  await expect(emit('session_shutdown', mkCtx(true))).resolves.toBeUndefined();
  expect(notifications).toEqual([]);
});

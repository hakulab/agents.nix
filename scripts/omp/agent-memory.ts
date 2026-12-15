// =================================================================================================
// OMP Agent Memory Extension
// =================================================================================================

import type { ExtensionAPI } from '@oh-my-pi/pi-coding-agent';

const agentMemory = '@agentMemory@';

export default function (pi: ExtensionAPI) {
  pi.on('session_start', async (_event, ctx) => {
    try {
      const run = await pi.exec(agentMemory, [
        '--cwd',
        ctx.cwd,
        'hook',
        'omp',
        '--event',
        'session-start',
      ]);
      const nudge = run.code === 0 ? run.stdout.trim() : '';
      if (nudge.length > 0 && ctx.hasUI) {
        ctx.ui.notify(nudge, 'info');
      }
    } catch {
      // Never block session startup if the memory hook fails.
    }
  });

  pi.on('session_shutdown', async (_event, ctx) => {
    try {
      await pi.exec(agentMemory, ['--cwd', ctx.cwd, 'hook', 'omp', '--event', 'session-end']);
    } catch {
      // Never block session shutdown if the memory hook fails.
    }
  });
}

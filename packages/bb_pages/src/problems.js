/** @typedef {{file: string, line?: number, message: string}} Problem */

/** Thrown when the content or the config is wrong. `problems` holds every one found. */
export class PagesError extends Error {
  /** @param {Problem[]} problems */
  constructor(problems) {
    super(problems.map(describe).join('\n'));
    this.name = 'PagesError';
    this.problems = problems;
  }
}

/** `blog/first.md:3: message` @param {Problem} problem */
export const describe = ({ file, line, message }) => `${file}${line ? `:${line}` : ''}: ${message}`;

import { ZodError } from 'zod';

export class ApiError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

export function handleError(err, _req, res, next) {
  if (res.headersSent) return next(err);
  if (err instanceof ApiError) return res.status(err.status).json({ error: err.message });
  if (err instanceof ZodError) {
    const fields = err.issues.map((issue) => ({
      field: issue.path.join('.') || 'body',
      message: issue.code === 'unrecognized_keys' ? 'Unexpected properties.' : issue.message,
    }));
    return res.status(400).json({ error: 'Invalid input.', fields });
  }
  if (err.type === 'entity.too.large') return res.status(413).json({ error: 'Request body is too large.' });
  if (err.status === 415) return res.status(415).json({ error: 'Unsupported request encoding.' });
  if (err.type === 'entity.parse.failed') return res.status(400).json({ error: 'Invalid JSON.' });
  if (err.code === 11000 && err.keyPattern?.email) {
    return res.status(409).json({ error: 'This email address is unavailable.' });
  }
  // Errors from drivers and body parsers can contain the original input.
  console.error('Request failed:', err.name);
  return res.status(500).json({ error: 'Unable to process request.' });
}

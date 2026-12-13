import 'express';

declare global {
  namespace Express {
    interface Request {
      userId?: string;
      deviceAttestation?: Record<string, unknown>;
    }
  }
}

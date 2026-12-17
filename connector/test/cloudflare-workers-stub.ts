/** Node has no "cloudflare:workers" module; the OAuth library only needs this class to exist. */
export class WorkerEntrypoint {
  constructor(
    public ctx?: unknown,
    public env?: unknown,
  ) {}
}

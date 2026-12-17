/** Node has no "cloudflare:workers" module; these stand in for the classes our code extends. */
export class WorkerEntrypoint {
  constructor(
    public ctx?: unknown,
    public env?: unknown,
  ) {}
}

export class DurableObject<Env = unknown> {
  constructor(
    public ctx: unknown,
    public env: Env,
  ) {}
}

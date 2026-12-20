// ============================================================================
// FlexBridge — the only channel between Flutter and the 3D engine.
// Incoming raw strings are validated (allow-list, schema, size) before any
// handler executes; outgoing events are serialized with the same guard.
// ============================================================================
import {
  BridgeValidationError,
  parseCommand,
  serializeEvent,
  type FlutterCommand,
  type JsEvent,
} from './protocol';

export type CommandHandler = (command: FlutterCommand) => void | Promise<void>;

export interface BridgeTransport {
  /** Deliver a JSON string to Flutter (JavaScriptChannel.postMessage). */
  post(json: string): void;
}

export class FlexBridge {
  private ready = false;
  private queue: FlutterCommand[] = [];

  constructor(
    private readonly transport: BridgeTransport,
    private readonly handler: CommandHandler,
  ) {}

  /** Flutter → engine. Never throws into the WebView: errors become events. */
  receiveFromFlutter(raw: string): void {
    let command: FlutterCommand;
    try {
      command = parseCommand(raw);
    } catch (e) {
      const message = e instanceof BridgeValidationError ? e.message : 'invalid command';
      this.send({ type: 'error', code: 'invalid_command', message });
      return;
    }
    if (!this.ready && command.type !== 'init') {
      // queue commands that arrive before init finishes (e.g. early selects)
      this.queue.push(command);
      return;
    }
    void this.run(command);
  }

  /** Called once init has fully configured the scene. */
  markReady(): void {
    this.ready = true;
    const queued = this.queue.splice(0);
    for (const c of queued) void this.run(c);
  }

  isReady(): boolean {
    return this.ready;
  }

  send(event: JsEvent): void {
    try {
      this.transport.post(serializeEvent(event));
    } catch (e) {
      // last-resort minimal error event; never throw across the bridge
      if (e instanceof BridgeValidationError) {
        try {
          this.transport.post(
            JSON.stringify({ type: 'error', code: 'payload_too_large', message: e.message }),
          );
        } catch {
          /* swallow — bridge must never crash the renderer */
        }
      }
    }
  }

  private async run(command: FlutterCommand): Promise<void> {
    try {
      await this.handler(command);
    } catch (e) {
      this.send({
        type: 'error',
        code: 'invalid_command',
        message: e instanceof Error ? e.message : 'command failed',
      });
    }
  }
}

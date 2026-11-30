import { Component, signal } from '@angular/core';

@Component({
  selector: 'app-root',
  styleUrl: './app.css',
  templateUrl: './app.html',
})
export class App {
  protected readonly webVersion = signal('loading');
  protected readonly apiVersion = signal('...');
  protected readonly apiHealth = signal('checking');
  protected readonly deploys = signal<string[]>([]);

  constructor() {
    void this.loadWebVersion();
    void this.loadApi();
  }

  private async loadWebVersion(): Promise<void> {
    try {
      const response = await fetch('/assets/version.json');
      const body = (await response.json()) as { version: string };
      this.webVersion.set(body.version);
    } catch {
      this.webVersion.set('unknown');
    }
  }

  private async loadApi(): Promise<void> {
    try {
      const [versionResponse, healthResponse, deploysResponse] = await Promise.all([
        fetch('/api/version'),
        fetch('/api/health'),
        fetch('/api/deploys'),
      ]);
      this.apiVersion.set(await versionResponse.text());
      this.apiHealth.set(healthResponse.ok ? 'ok' : 'error');
      if (deploysResponse.ok) {
        this.deploys.set((await deploysResponse.json()) as string[]);
      }
    } catch {
      this.apiHealth.set('error');
    }
  }
}

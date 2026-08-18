import { Component, computed, signal } from '@angular/core';
import { RouterOutlet, RouterModule } from '@angular/router';

type ThemeMode = 'light' | 'dark';

@Component({
  selector: 'app-root',
  imports: [RouterOutlet, RouterModule],
  templateUrl: './app.html',
  styleUrl: './app.css'
})
export class App {
  readonly currentTheme = signal<ThemeMode>(this.resolveInitialTheme());

  readonly currentThemeLabel = computed(() =>
    this.currentTheme() === 'dark' ? 'Switch to Light' : 'Switch to Dark',
  );

  readonly themeAriaLabel = computed(() =>
    this.currentTheme() === 'dark' ? 'Activate light mode' : 'Activate dark mode',
  );

  constructor() {
    this.applyTheme(this.currentTheme());
  }

  toggleTheme(): void {
    const nextTheme: ThemeMode = this.currentTheme() === 'dark' ? 'light' : 'dark';
    this.currentTheme.set(nextTheme);
    this.applyTheme(nextTheme);
  }

  private resolveInitialTheme(): ThemeMode {
    const savedTheme = localStorage.getItem('azurefinops-theme');
    if (savedTheme === 'light' || savedTheme === 'dark') {
      return savedTheme;
    }

    return window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  }

  private applyTheme(theme: ThemeMode): void {
    document.documentElement.setAttribute('data-theme', theme);
    localStorage.setItem('azurefinops-theme', theme);
  }
}

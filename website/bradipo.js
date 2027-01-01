/* bradipo, running in a web page: the timer, the menu, the breaks and the settings window, as in the app.
 *
 * In the page
 *
 *   data-bradipo="status-item"      Becomes the sloth, or the countdown, that opens the menu. It's in a bar that stays at
 *                                   the top of the window.
 *   data-bradipo="settings"         Becomes the settings window.
 *   data-bradipo="settings-note"    Says what the section that shows can do only in the app, in the page's own look, and
 *                                   has the buttons to pretend that a call or an app is on. Its height stays the same
 *                                   across the sections.
 *   data-settings-section="rhythm"  A block that explains a section. Scrolling to it selects the section, and
 *                                   clicking the section in the sidebar scrolls to it.
 *
 * During a break or a preview, <html> has `data-break="short"` or `"long"`. What a page can set in CSS is in bradipo.css.
 *
 * The behavior and the words are those of the app: BreakTimer.swift, StatusText.swift, BreakOverlay.swift,
 * BreakCardPlacement.swift, TimerMenuHeader.swift, BreakCycleStrip.swift, SettingsCatalog.swift, SettingsSearch.swift and
 * Localizable.strings. */

const Bradipo = (() => {
  "use strict";

  const VERSION = "0.1.6";
  const IMAGES = new URL("images/", document.currentScript.src).href;
  const root = document.documentElement;

  // MARK: Elements

  /** el("button.bradipo-popup", { type: "button", onclick: f }, "Text", node) */
  function el(name, attributes = {}, ...children) {
    const [tag, ...classes] = name.split(".");
    const node = document.createElement(tag);
    if (classes.length) node.className = classes.join(" ");
    for (const [key, value] of Object.entries(attributes)) {
      if (key in node) node[key] = value;
      else if (value !== null) node.setAttribute(key, value);
    }
    node.append(...children.flat().filter((child) => child !== null && child !== false));
    return node;
  }

  const button = (name, attributes, ...children) => el(name, { type: "button", ...attributes }, ...children);

  /** Text whose `code` and [links](https://…) become elements. */
  function rich(text) {
    return text.split(/(`[^`]+`|\[[^\]]+\]\([^)]+\))/).map((part) => {
      if (part.startsWith("`")) return el("code", {}, part.slice(1, -1));
      const link = part.match(/^\[(.+)\]\((.+)\)$/);
      return link ? el("a", { href: link[2] }, link[1]) : part;
    });
  }

  /** SF Symbols as the app draws them: [width, height, path] in points, named after their place and the symbol. */
  const ICONS = {
    "sidebar-bolt.fill": [13, 17, "M2 8.81C2 9.06 2.19 9.25 2.47 9.25L5.93 9.25L4.11 14.09C3.86 14.76 4.55 15.11 4.99 14.57L10.57 7.71C10.68 7.57 10.74 7.45 10.74 7.3C10.74 7.05 10.54 6.86 10.27 6.86L6.81 6.86L8.62 2.02C8.88 1.35 8.19 1 7.75 1.54L2.16 8.4C2.05 8.54 2 8.66 2 8.81Z"],
    "sidebar-briefcase.fill": [17, 14, "M4.89 3.69L6.07 3.69L6.07 2.7C6.07 2.3 6.3 2.08 6.71 2.08L9.36 2.08C9.77 2.08 9.99 2.3 9.99 2.7L9.99 3.69L11.18 3.69L11.18 2.65C11.18 1.54 10.56 1 9.43 1L6.63 1C5.54 1 4.89 1.54 4.89 2.65ZM2.83 7.51L6.9 7.51L6.9 7.12C6.9 6.64 7.16 6.37 7.62 6.37L8.45 6.37C8.92 6.37 9.17 6.64 9.17 7.12L9.17 7.51L13.24 7.51C14.45 7.51 15.07 6.85 15.07 5.75L15.07 5.18C15.07 3.9 14.39 3.24 13.11 3.24L2.96 3.24C1.68 3.24 1 3.9 1 5.18L1 5.75C1 6.85 1.61 7.51 2.83 7.51ZM2.96 12.88L13.11 12.88C14.39 12.88 15.07 12.22 15.07 10.94L15.07 7.77C14.6 8.16 14.01 8.36 13.24 8.36L9.16 8.36L9.16 8.67C9.16 9.15 8.91 9.41 8.44 9.41L7.63 9.41C7.16 9.41 6.91 9.15 6.91 8.67L6.91 8.36L2.83 8.36C2.06 8.36 1.47 8.16 1 7.77L1 10.94C1 12.22 1.68 12.88 2.96 12.88Z"],
    "sidebar-chart.bar.fill": [18, 14, "M13.47 12.08L15.08 12.08C16 12.08 16.51 11.58 16.51 10.7L16.51 2.38C16.51 1.5 16 1 15.08 1L13.47 1C12.55 1 12.04 1.5 12.04 2.39L12.04 10.7C12.04 11.58 12.55 12.08 13.47 12.08ZM7.95 12.08L9.56 12.08C10.48 12.08 10.99 11.58 10.99 10.7L10.99 4.09C10.99 3.21 10.48 2.71 9.56 2.71L7.95 2.71C7.03 2.71 6.52 3.21 6.52 4.09L6.52 10.7C6.52 11.58 7.03 12.08 7.95 12.08ZM2.43 12.08L4.04 12.08C4.96 12.08 5.47 11.58 5.47 10.7L5.47 5.8C5.47 4.92 4.96 4.42 4.04 4.42L2.43 4.42C1.51 4.42 1 4.92 1 5.81L1 10.7C1 11.58 1.51 12.08 2.43 12.08Z"],
    "sidebar-gearshape.fill": [15, 15, "M6.77 13.6L7.83 13.6C8.21 13.6 8.5 13.37 8.59 13L8.87 11.79C9.05 11.73 9.23 11.66 9.39 11.58L10.44 12.24C10.76 12.43 11.13 12.4 11.39 12.14L12.14 11.39C12.4 11.12 12.43 10.74 12.23 10.42L11.59 9.37C11.66 9.21 11.73 9.04 11.79 8.88L13.01 8.59C13.37 8.5 13.6 8.22 13.6 7.84L13.6 6.79C13.6 6.42 13.37 6.13 13.01 6.05L11.8 5.75C11.74 5.57 11.66 5.4 11.6 5.26L12.24 4.18C12.44 3.86 12.42 3.5 12.15 3.23L11.39 2.48C11.12 2.24 10.78 2.19 10.47 2.37L9.39 3.04C9.23 2.96 9.06 2.89 8.87 2.83L8.59 1.6C8.49 1.23 8.21 1 7.83 1L6.77 1C6.39 1 6.11 1.23 6.02 1.6L5.73 2.82C5.55 2.88 5.37 2.95 5.21 3.03L4.13 2.37C3.81 2.19 3.47 2.22 3.21 2.48L2.45 3.23C2.18 3.5 2.16 3.86 2.35 4.18L3 5.26C2.94 5.4 2.86 5.57 2.8 5.75L1.6 6.05C1.23 6.13 1 6.42 1 6.79L1 7.84C1 8.22 1.23 8.5 1.6 8.59L2.82 8.88C2.87 9.04 2.94 9.21 3.01 9.37L2.37 10.42C2.16 10.74 2.2 11.12 2.46 11.39L3.21 12.14C3.47 12.4 3.84 12.43 4.16 12.24L5.22 11.58C5.37 11.66 5.55 11.73 5.73 11.79L6.02 13C6.1 13.37 6.39 13.6 6.77 13.6ZM7.3 9.34C6.18 9.34 5.27 8.42 5.27 7.3C5.27 6.18 6.18 5.26 7.3 5.26C8.42 5.26 9.34 6.18 9.34 7.3C9.34 8.42 8.42 9.34 7.3 9.34Z"],
    "sidebar-inset.filled.bottomthird.rectangle": [16, 14, "M2.98 12.05L12.93 12.05C14.23 12.05 14.92 11.36 14.92 10.08L14.92 2.97C14.92 1.69 14.23 1 12.93 1L2.98 1C1.69 1 1 1.69 1 2.97L1 10.08C1 11.37 1.69 12.05 2.98 12.05ZM3.1 10.74C2.58 10.74 2.3 10.48 2.3 9.95L2.3 3.1C2.3 2.56 2.58 2.31 3.1 2.31L12.82 2.31C13.33 2.31 13.61 2.56 13.61 3.1L13.61 9.95C13.61 10.48 13.33 10.74 12.82 10.74ZM3.62 9.85L12.3 9.85C12.6 9.85 12.72 9.72 12.72 9.42L12.72 8.11C12.72 7.81 12.6 7.68 12.3 7.68L3.62 7.68C3.32 7.68 3.2 7.81 3.2 8.11L3.2 9.42C3.2 9.72 3.32 9.85 3.62 9.85Z"],
    "sidebar-speaker.wave.2.fill": [18, 13, "M13.86 10.56C14.16 10.74 14.52 10.67 14.72 10.37C15.49 9.26 15.94 7.8 15.94 6.29C15.94 4.78 15.5 3.31 14.72 2.21C14.52 1.9 14.16 1.84 13.86 2.02C13.54 2.21 13.49 2.61 13.72 2.96C14.34 3.88 14.68 5.06 14.68 6.29C14.68 7.52 14.33 8.7 13.72 9.62C13.5 9.97 13.54 10.36 13.86 10.56ZM11.39 8.97C11.67 9.15 12.04 9.08 12.23 8.81C12.72 8.15 13.01 7.24 13.01 6.29C13.01 5.34 12.72 4.43 12.23 3.77C12.04 3.49 11.67 3.43 11.39 3.61C11.07 3.82 11.01 4.2 11.26 4.6C11.58 5.05 11.75 5.65 11.75 6.29C11.75 6.92 11.57 7.53 11.26 7.98C11.01 8.38 11.07 8.76 11.39 8.97ZM8.48 11.59C8.96 11.59 9.31 11.24 9.31 10.77L9.31 1.85C9.31 1.38 8.96 1 8.47 1C8.16 1 7.93 1.13 7.59 1.45L5.17 3.7C5.14 3.74 5.09 3.76 5.05 3.76L3.4 3.76C2.49 3.76 2 4.26 2 5.22L2 7.39C2 8.34 2.49 8.85 3.4 8.85L5.04 8.85C5.09 8.85 5.14 8.86 5.17 8.89L7.59 11.17C7.9 11.46 8.16 11.59 8.48 11.59Z"],
    "sidebar-square.grid.2x2.fill": [14, 14, "M8.33 12.05L10.68 12.05C11.6 12.05 12.05 11.61 12.05 10.67L12.05 8.35C12.05 7.41 11.6 6.97 10.68 6.97L8.33 6.97C7.41 6.97 6.96 7.41 6.96 8.35L6.96 10.67C6.96 11.61 7.41 12.05 8.33 12.05ZM2.37 12.05L4.72 12.05C5.64 12.05 6.09 11.61 6.09 10.67L6.09 8.35C6.09 7.41 5.64 6.97 4.72 6.97L2.37 6.97C1.44 6.97 1 7.41 1 8.35L1 10.67C1 11.61 1.44 12.05 2.37 12.05ZM8.33 6.09L10.68 6.09C11.6 6.09 12.05 5.65 12.05 4.7L12.05 2.39C12.05 1.44 11.6 1 10.68 1L8.33 1C7.41 1 6.96 1.44 6.96 2.39L6.96 4.7C6.96 5.65 7.41 6.09 8.33 6.09ZM2.37 6.09L4.72 6.09C5.64 6.09 6.09 5.65 6.09 4.7L6.09 2.39C6.09 1.44 5.64 1 4.72 1L2.37 1C1.44 1 1 1.44 1 2.39L1 4.7C1 5.65 1.44 6.09 2.37 6.09Z"],
    "sidebar-timer": [15, 15, "M7.11 13.22C10.48 13.22 13.22 10.48 13.22 7.11C13.22 3.73 10.48 1 7.11 1C6.72 1 6.48 1.23 6.48 1.61L6.48 3.37C6.48 3.7 6.71 3.95 7.04 3.95C7.37 3.95 7.6 3.7 7.6 3.37L7.6 2.37C9.82 2.58 11.88 4.47 11.88 7.11C11.88 9.74 9.74 11.88 7.11 11.88C4.47 11.88 2.34 9.74 2.34 7.11C2.34 5.97 2.74 4.95 3.39 4.14C3.64 3.79 3.68 3.43 3.39 3.15C3.1 2.87 2.64 2.9 2.35 3.29C1.51 4.33 1 5.66 1 7.11C1 10.48 3.74 13.22 7.11 13.22ZM7.11 8.13C7.67 8.13 8.13 7.67 8.13 7.11C8.13 6.77 7.96 6.45 7.67 6.26L4.96 4.41C4.58 4.16 4.22 4.52 4.46 4.91L6.22 7.61C6.42 7.93 6.74 8.13 7.11 8.13Z"],
    "sidebar-video.fill": [18, 12, "M4.06 10.75L10.14 10.75C11.45 10.75 12.2 10.02 12.2 8.74L12.2 3.01C12.2 1.73 11.5 1 10.19 1L4.06 1C2.79 1 2 1.73 2 3.01L2 8.8C2 10.07 2.75 10.75 4.06 10.75ZM13.09 7.85L15.02 9.51C15.29 9.74 15.56 9.88 15.83 9.88C16.32 9.88 16.66 9.54 16.66 9.01L16.66 2.79C16.66 2.26 16.32 1.91 15.83 1.91C15.56 1.91 15.29 2.06 15.02 2.29L13.09 3.94Z"],
    "menu-arrow.counterclockwise": [13, 15, "M6.27 13.82C9.19 13.82 11.55 11.46 11.55 8.55C11.55 5.64 9.19 3.28 6.27 3.28C5.68 3.28 5.1 3.38 4.58 3.56C4.34 3.64 4.09 3.84 4.09 4.2C4.09 4.7 4.58 4.94 4.98 4.8C5.38 4.65 5.82 4.58 6.27 4.58C8.47 4.58 10.24 6.35 10.24 8.55C10.24 10.74 8.47 12.51 6.27 12.51C4.08 12.51 2.3 10.74 2.3 8.55C2.3 8.19 2.01 7.9 1.65 7.9C1.3 7.9 1 8.19 1 8.55C1 11.46 3.36 13.82 6.27 13.82ZM4.81 4.08L6.87 2.09C6.98 1.98 7.05 1.83 7.05 1.65C7.05 1.29 6.77 1 6.41 1C6.23 1 6.08 1.07 5.97 1.19L3.57 3.63C3.44 3.76 3.36 3.93 3.36 4.1C3.36 4.29 3.43 4.44 3.57 4.58L5.97 7.01C6.08 7.12 6.23 7.18 6.41 7.18C6.77 7.18 7.05 6.9 7.05 6.54C7.05 6.37 6.98 6.23 6.87 6.11Z"],
    "menu-chevron.down": [13, 9, "M6.27 7.14C6.51 7.13 6.71 7.04 6.9 6.85L11.3 2.34C11.45 2.2 11.53 2.01 11.53 1.8C11.53 1.35 11.18 1 10.74 1C10.53 1 10.32 1.09 10.17 1.25L6 5.53L6.53 5.53L2.36 1.25C2.21 1.09 2.01 1 1.79 1C1.35 1 1 1.35 1 1.8C1 2.01 1.08 2.19 1.23 2.35L5.64 6.85C5.83 7.05 6.02 7.14 6.27 7.14Z"],
    "menu-minus": [12, 4, "M1.75 2.51L10.15 2.51C10.55 2.51 10.89 2.17 10.89 1.76C10.89 1.35 10.55 1 10.15 1L1.75 1C1.36 1 1 1.35 1 1.76C1 2.17 1.36 2.51 1.75 2.51Z"],
    "menu-pause.fill": [10, 13, "M1.88 11.24L3.29 11.24C3.87 11.24 4.16 10.94 4.16 10.36L4.16 1.88C4.16 1.29 3.87 1 3.29 1L1.88 1C1.3 1 1 1.3 1 1.88L1 10.36C1 10.94 1.29 11.24 1.88 11.24ZM6.45 11.24L7.85 11.24C8.43 11.24 8.73 10.94 8.73 10.36L8.73 1.88C8.73 1.29 8.43 1 7.85 1L6.45 1C5.87 1 5.57 1.3 5.57 1.88L5.57 10.36C5.57 10.94 5.86 11.24 6.45 11.24Z"],
    "menu-play.fill": [11, 13, "M1 10.41C1 11.09 1.41 11.44 1.91 11.44C2.12 11.44 2.35 11.37 2.56 11.25L9.55 7.17C10.07 6.87 10.3 6.62 10.3 6.22C10.3 5.82 10.07 5.57 9.55 5.26L2.56 1.18C2.35 1.06 2.12 1 1.91 1C1.41 1 1 1.34 1 2.03Z"],
    "menu-plus": [12, 12, "M6.71 10.16L6.71 1.76C6.71 1.35 6.37 1 5.96 1C5.54 1 5.2 1.35 5.2 1.76L5.2 10.16C5.2 10.57 5.54 10.92 5.96 10.92C6.37 10.92 6.71 10.57 6.71 10.16ZM1.76 6.71L10.16 6.71C10.57 6.71 10.91 6.37 10.91 5.96C10.91 5.54 10.57 5.2 10.16 5.2L1.76 5.2C1.34 5.2 1 5.54 1 5.96C1 6.37 1.34 6.71 1.76 6.71Z"],
    "menu-zzz": [14, 15, "M4.45 13.57L6.82 13.57C7.15 13.57 7.35 13.38 7.35 13.07C7.35 12.75 7.15 12.57 6.82 12.57L5.26 12.57L5.26 12.54L7.01 10.42C7.22 10.16 7.3 9.98 7.3 9.77C7.3 9.41 7.05 9.19 6.65 9.19L4.3 9.19C3.98 9.19 3.77 9.39 3.77 9.7C3.77 10.02 3.98 10.21 4.3 10.21L5.9 10.21L5.9 10.23L4.05 12.45C3.88 12.66 3.83 12.79 3.83 12.99C3.83 13.33 4.08 13.57 4.45 13.57ZM8.93 10.31L11.88 10.31C12.23 10.31 12.45 10.1 12.45 9.76C12.45 9.44 12.23 9.24 11.88 9.24L9.77 9.24L9.77 9.21L12.08 6.44C12.3 6.17 12.38 6 12.38 5.79C12.38 5.39 12.11 5.14 11.65 5.14L8.78 5.14C8.43 5.14 8.21 5.34 8.21 5.68C8.21 6.01 8.43 6.21 8.78 6.21L10.89 6.21L10.89 6.24L8.5 9.11C8.33 9.32 8.26 9.47 8.26 9.68C8.26 10.05 8.53 10.31 8.93 10.31ZM2.73 7.13L6.46 7.13C6.81 7.13 7.04 6.93 7.04 6.58C7.04 6.24 6.81 6.03 6.46 6.03L3.62 6.03L3.62 6.01L6.7 2.3C6.91 2.05 6.98 1.88 6.98 1.67C6.98 1.26 6.69 1 6.22 1L2.59 1C2.23 1 2 1.21 2 1.55C2 1.89 2.23 2.1 2.59 2.1L5.41 2.1L5.41 2.13L2.25 5.94C2.1 6.12 2.05 6.27 2.05 6.49C2.05 6.86 2.33 7.13 2.73 7.13Z"],
    "banner-arrow.counterclockwise": [12, 14, "M5.89 12.88C8.59 12.88 10.77 10.69 10.77 7.99C10.77 5.29 8.59 3.11 5.89 3.11C5.35 3.11 4.84 3.19 4.38 3.35C4.11 3.43 3.86 3.67 3.86 4.02C3.86 4.55 4.38 4.81 4.79 4.67C5.13 4.55 5.5 4.49 5.89 4.49C7.82 4.49 9.39 6.06 9.39 7.99C9.39 9.92 7.82 11.49 5.89 11.49C3.95 11.49 2.38 9.92 2.38 7.99C2.38 7.61 2.07 7.3 1.69 7.3C1.31 7.3 1 7.61 1 7.99C1 10.69 3.19 12.88 5.89 12.88ZM4.61 3.9L6.46 2.14C6.58 2.02 6.64 1.88 6.64 1.69C6.64 1.31 6.35 1 5.98 1C5.79 1 5.63 1.07 5.51 1.2L3.32 3.43C3.18 3.57 3.1 3.75 3.1 3.93C3.1 4.12 3.17 4.29 3.32 4.43L5.51 6.65C5.63 6.77 5.79 6.84 5.98 6.84C6.35 6.84 6.64 6.54 6.64 6.16C6.64 5.98 6.57 5.83 6.45 5.72Z"],
    "banner-chevron.down": [11, 8, "M5.47 6.31C5.72 6.3 5.92 6.22 6.11 6.02L9.72 2.32C9.87 2.18 9.94 2 9.94 1.79C9.94 1.35 9.6 1 9.17 1C8.96 1 8.75 1.09 8.59 1.25L5.28 4.67L5.68 4.67L2.35 1.25C2.19 1.09 1.99 1 1.78 1C1.35 1 1 1.35 1 1.79C1 2 1.08 2.17 1.22 2.33L4.83 6.02C5.03 6.22 5.23 6.31 5.47 6.31Z"],
    "banner-minus": [12, 4, "M1.8 2.63L9.39 2.63C9.82 2.63 10.19 2.26 10.19 1.82C10.19 1.37 9.82 1 9.39 1L1.8 1C1.39 1 1 1.37 1 1.82C1 2.26 1.39 2.63 1.8 2.63Z"],
    "banner-plus": [12, 12, "M6.42 9.4L6.42 1.82C6.42 1.37 6.06 1 5.61 1C5.16 1 4.79 1.37 4.79 1.82L4.79 9.4C4.79 9.85 5.16 10.22 5.61 10.22C6.06 10.22 6.42 9.85 6.42 9.4ZM1.82 6.42L9.4 6.42C9.85 6.42 10.21 6.06 10.21 5.61C10.21 5.16 9.85 4.79 9.4 4.79L1.82 4.79C1.37 4.79 1 5.16 1 5.61C1 6.06 1.37 6.42 1.82 6.42Z"],
    "banner-zzz": [13, 14, "M4.33 12.7L6.49 12.7C6.84 12.7 7.06 12.49 7.06 12.16C7.06 11.83 6.84 11.62 6.49 11.62L5.22 11.62L5.22 11.6L6.71 9.78C6.92 9.53 7 9.35 7 9.14C7 8.76 6.74 8.53 6.33 8.53L4.19 8.53C3.85 8.53 3.62 8.74 3.62 9.07C3.62 9.4 3.85 9.61 4.19 9.61L5.5 9.61L5.5 9.63L3.9 11.54C3.73 11.75 3.68 11.88 3.68 12.09C3.68 12.44 3.95 12.7 4.33 12.7ZM8.56 9.69L11.26 9.69C11.62 9.69 11.86 9.47 11.86 9.12C11.86 8.78 11.62 8.56 11.26 8.56L9.48 8.56L9.48 8.54L11.49 6.13C11.71 5.86 11.79 5.69 11.79 5.48C11.79 5.07 11.5 4.81 11.05 4.81L8.42 4.81C8.06 4.81 7.83 5.02 7.83 5.37C7.83 5.72 8.06 5.94 8.42 5.94L10.2 5.94L10.2 5.96L8.11 8.47C7.94 8.68 7.87 8.83 7.87 9.04C7.87 9.42 8.15 9.69 8.56 9.69ZM2.75 6.77L6.16 6.77C6.53 6.77 6.77 6.55 6.77 6.19C6.77 5.83 6.53 5.61 6.16 5.61L3.72 5.61L3.72 5.59L6.44 2.33C6.65 2.08 6.71 1.91 6.71 1.69C6.71 1.26 6.41 1 5.94 1L2.62 1C2.24 1 2 1.22 2 1.58C2 1.94 2.24 2.16 2.62 2.16L5.05 2.16L5.05 2.18L2.25 5.55C2.1 5.73 2.04 5.89 2.04 6.1C2.04 6.5 2.33 6.77 2.75 6.77Z"],
    "status-hourglass.bottomhalf.filled": [10, 14, "M2.15 12.16L7.08 12.16C7.79 12.16 8.23 11.74 8.23 11L8.23 10.9C8.23 9.4 6.68 7.87 6 7.2C5.62 6.82 5.61 6.34 6 5.94C6.68 5.27 8.23 3.75 8.23 2.24L8.23 2.15C8.23 1.42 7.79 1 7.08 1L2.15 1C1.44 1 1 1.42 1 2.15L1 2.24C1 3.75 2.55 5.27 3.22 5.94C3.62 6.34 3.61 6.82 3.22 7.2C2.55 7.87 1 9.4 1 10.9L1 11C1 11.74 1.44 12.16 2.15 12.16ZM5.17 5.52C4.78 5.88 4.45 5.88 4.05 5.52C3.69 5.19 2.62 4.07 2.15 3.36C1.99 3.12 2.05 2.87 2.32 2.87L6.9 2.87C7.18 2.87 7.24 3.12 7.07 3.36C6.61 4.07 5.54 5.19 5.17 5.52Z"],
    "status-moon.fill": [12, 12, "M5.64 10.11C7.54 10.11 9.15 8.98 9.87 7.4C10.09 6.9 9.74 6.62 9.33 6.79C8.95 6.95 8.39 7.06 7.91 7.06C5.47 7.06 4.08 5.68 4.08 3.24C4.08 2.76 4.21 2.19 4.39 1.77C4.59 1.31 4.27 1 3.79 1.21C2.17 1.91 1 3.55 1 5.47C1 8.03 3.08 10.11 5.64 10.11Z"],
    "status-pause.fill": [13, 14, "M3.02 12.44L4.58 12.44C5.25 12.44 5.6 12.1 5.6 11.42L5.6 2.02C5.6 1.34 5.25 1 4.58 1L3.02 1C2.34 1 2 1.34 2 2.02L2 11.42C2 12.1 2.33 12.44 3.02 12.44ZM8.16 12.44L9.72 12.44C10.39 12.44 10.74 12.1 10.74 11.42L10.74 2.02C10.74 1.34 10.39 1 9.72 1L8.16 1C7.48 1 7.14 1.34 7.14 2.02L7.14 11.42C7.14 12.1 7.47 12.44 8.16 12.44Z"],
    "settings-chevron.down": [10, 7, "M4.95 5.6C5.13 5.6 5.29 5.53 5.42 5.39L8.73 2.01C8.84 1.9 8.9 1.76 8.9 1.6C8.9 1.27 8.64 1 8.31 1C8.15 1 7.99 1.07 7.87 1.19L4.75 4.39L5.15 4.39L2.02 1.19C1.91 1.07 1.76 1 1.59 1C1.26 1 1 1.27 1 1.6C1 1.76 1.06 1.89 1.17 2.01L4.48 5.39C4.62 5.54 4.77 5.6 4.95 5.6Z"],
    "settings-chevron.up.chevron.down": [10, 14, "M4.88 1C4.66 1 4.47 1.09 4.3 1.26L1.25 4.18C1.1 4.33 1 4.5 1 4.72C1 5.14 1.34 5.44 1.72 5.44C1.9 5.44 2.09 5.39 2.25 5.23L4.88 2.66L7.5 5.23C7.66 5.39 7.85 5.44 8.03 5.44C8.41 5.44 8.75 5.14 8.75 4.72C8.75 4.5 8.65 4.33 8.51 4.18L5.46 1.26C5.28 1.09 5.1 1 4.88 1ZM4.88 12.09C5.1 12.09 5.28 12 5.46 11.83L8.51 8.9C8.65 8.76 8.75 8.58 8.75 8.37C8.75 7.95 8.41 7.64 8.03 7.64C7.85 7.64 7.66 7.7 7.5 7.85L4.88 10.42L2.25 7.85C2.09 7.7 1.9 7.64 1.72 7.64C1.34 7.64 1 7.95 1 8.37C1 8.58 1.1 8.76 1.25 8.9L4.3 11.83C4.47 12 4.66 12.09 4.88 12.09Z"],
    "settings-chevron.up": [10, 7, "M1.17 4.59C1.06 4.7 1 4.84 1 5C1 5.34 1.26 5.6 1.59 5.6C1.76 5.6 1.91 5.54 2.02 5.42L5.15 2.2L4.75 2.2L7.87 5.42C7.99 5.54 8.15 5.6 8.31 5.6C8.64 5.6 8.9 5.34 8.9 5C8.9 4.84 8.84 4.7 8.73 4.59L5.42 1.21C5.29 1.07 5.13 1 4.95 1C4.77 1 4.62 1.07 4.48 1.21Z"],
    "settings-info.circle": [15, 15, "M7.47 13.94C11.05 13.94 13.95 11.05 13.95 7.47C13.95 3.89 11.05 1 7.47 1C3.9 1 1 3.89 1 7.47C1 11.05 3.9 13.94 7.47 13.94ZM7.47 12.87C4.49 12.87 2.08 10.45 2.08 7.47C2.08 4.49 4.49 2.07 7.47 2.07C10.45 2.07 12.87 4.49 12.87 7.47C12.87 10.45 10.45 12.87 7.47 12.87ZM6.03 10.94L9.22 10.94C9.47 10.94 9.67 10.76 9.67 10.49C9.67 10.24 9.47 10.05 9.22 10.05L8.16 10.05L8.16 6.9C8.16 6.55 7.98 6.33 7.67 6.33L6.14 6.33C5.88 6.33 5.67 6.53 5.67 6.77C5.67 7.04 5.88 7.22 6.14 7.22L7.15 7.22L7.15 10.05L6.03 10.05C5.77 10.05 5.57 10.24 5.57 10.49C5.57 10.76 5.77 10.94 6.03 10.94ZM7.42 5.35C7.9 5.35 8.28 4.97 8.28 4.49C8.28 4.01 7.9 3.62 7.42 3.62C6.94 3.62 6.55 4.01 6.55 4.49C6.55 4.97 6.94 5.35 7.42 5.35Z"],
    "settings-magnifyingglass": [15, 15, "M1 6.07C1 8.86 3.27 11.12 6.06 11.12C7.17 11.12 8.18 10.77 9.01 10.17L12.14 13.31C12.28 13.45 12.47 13.52 12.67 13.52C13.1 13.52 13.4 13.19 13.4 12.77C13.4 12.57 13.33 12.39 13.19 12.25L10.08 9.13C10.74 8.28 11.13 7.22 11.13 6.07C11.13 3.27 8.86 1 6.06 1C3.27 1 1 3.27 1 6.07ZM2.09 6.07C2.09 3.87 3.86 2.09 6.06 2.09C8.26 2.09 10.05 3.87 10.05 6.07C10.05 8.26 8.26 10.05 6.06 10.05C3.86 10.05 2.09 8.26 2.09 6.07Z"],
    "settings-minus.circle": [15, 15, "M7.47 13.94C11.05 13.94 13.95 11.05 13.95 7.47C13.95 3.89 11.05 1 7.47 1C3.9 1 1 3.89 1 7.47C1 11.05 3.9 13.94 7.47 13.94ZM7.47 12.87C4.49 12.87 2.08 10.45 2.08 7.47C2.08 4.49 4.49 2.07 7.47 2.07C10.45 2.07 12.87 4.49 12.87 7.47C12.87 10.45 10.45 12.87 7.47 12.87ZM4.98 8.01L9.96 8.01C10.31 8.01 10.56 7.82 10.56 7.49C10.56 7.14 10.33 6.95 9.96 6.95L4.98 6.95C4.61 6.95 4.38 7.14 4.38 7.49C4.38 7.82 4.62 8.01 4.98 8.01Z"],
    "settings-plus.circle": [15, 15, "M7.47 13.94C11.05 13.94 13.95 11.05 13.95 7.47C13.95 3.89 11.05 1 7.47 1C3.9 1 1 3.89 1 7.47C1 11.05 3.9 13.94 7.47 13.94ZM7.47 12.87C4.49 12.87 2.08 10.45 2.08 7.47C2.08 4.49 4.49 2.07 7.47 2.07C10.45 2.07 12.87 4.49 12.87 7.47C12.87 10.45 10.45 12.87 7.47 12.87ZM8 9.87L8 5.06C8 4.74 7.78 4.52 7.46 4.52C7.15 4.52 6.93 4.74 6.93 5.06L6.93 9.87C6.93 10.18 7.15 10.41 7.46 10.41C7.78 10.41 8 10.19 8 9.87ZM5.07 7.99L9.87 7.99C10.19 7.99 10.41 7.78 10.41 7.47C10.41 7.15 10.19 6.93 9.87 6.93L5.07 6.93C4.75 6.93 4.53 7.15 4.53 7.47C4.53 7.78 4.75 7.99 5.07 7.99Z"],
    "settings-xmark.circle.fill": [15, 15, "M7.47 13.94C11.04 13.94 13.95 11.04 13.95 7.47C13.95 3.9 11.04 1 7.47 1C3.9 1 1 3.9 1 7.47C1 11.04 3.9 13.94 7.47 13.94ZM9.24 4.85L10.09 5.7L8.32 7.47L10.09 9.24L9.24 10.09L7.47 8.32L5.7 10.09L4.85 9.24L6.62 7.47L4.85 5.7L5.7 4.85L7.47 6.62Z"],
  };

  function icon(name) {
    const [width, height, path] = ICONS[name];
    const span = document.createElement("span");
    span.innerHTML = `<svg class="bradipo-icon" data-icon="${name}" viewBox="0 0 ${width} ${height}" style="--w: ${width}; --h: ${height}"
      aria-hidden="true"><path d="${path}"/></svg>`;
    return span.firstChild;
  }

  /** Changes the icon only if it's another, so that a tick redraws nothing. */
  function setIcon(node, name) {
    if (node.firstElementChild?.dataset.icon !== name) node.replaceChildren(icon(name));
  }

  function setText(node, text) {
    if (node.textContent !== text) node.textContent = text;
  }

  let lastId = 0;
  const newId = () => `bradipo-${++lastId}`;

  const clamp = (value, least, most) => Math.min(most, Math.max(least, value));
  const reducesMotion = () => matchMedia("(prefers-reduced-motion: reduce)").matches;

  // MARK: Settings

  const PHRASES = {
    short: ["Walk around the room", "Look into the distance and blink slowly",
      "March in place at a comfortable pace", "Lift one knee at a time while seated"].join("\n"),
    long: ["Take an easy walk away from your desk", "Walk down the hall and back",
      "Head outside for a short walk", "Move your arms and legs to a favorite song"].join("\n"),
  };

  const LONGEST = 99 * 60 + 59;

  /** The lengths are in seconds. */
  const DEFAULTS = {
    work: 20 * 60, short: 2 * 60, longBreaks: true, long: 5 * 60, shortsBeforeLong: 2, snooze: 2 * 60,
    hoursOnly: false,
    // The blocks of each day from Sunday, as minutes after midnight: 9:00 to 17:00, Monday to Friday.
    hours: [0, 1, 2, 3, 4, 5, 6].map((day) => (day % 6 ? [[9 * 60, 17 * 60]] : [])),
    banner: true, shortPhrases: PHRASES.short, longPhrases: PHRASES.long,
    accent: "#92b4ca", glow: 0.26, screenSharing: false,
    startSound: false, startSoundName: "Pluck", endSound: false, endSoundName: "Crystal",
    startScript: "", endScript: "", startShortcut: "", endShortcut: "",
    deferMeetings: true, cameraHolds: true, meetingGrace: 0, ignoredApps: [],
    deferFullScreen: false, appGrace: 0, holdingApps: [],
    keepHistory: true, launchAtLogin: false,
    // When the countdown takes the sloth's place: "always", "nearBreaks", "duringBreaks" or "never".
    menuBar: "never",
  };

  const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

  const STORE = "bradipo";
  const saved = (() => {
    try {
      return JSON.parse(localStorage.getItem(STORE)) ?? {};
    } catch {
      return {};
    }
  })();

  /** What a saved value has to be where the type of its default doesn't say enough. */
  const CHECKS = {
    accent: (value) => /^#[\da-f]{6}$/i.test(value), ignoredApps: Array.isArray, holdingApps: Array.isArray,
    hours: (value) => value?.length === 7 && value.every(Array.isArray),
  };
  let settings = { ...DEFAULTS };
  for (const [key, value] of Object.entries(saved.settings ?? {})) {
    if (key in DEFAULTS && typeof value === typeof DEFAULTS[key] && (CHECKS[key]?.(value) ?? true)) settings[key] = value;
  }
  /** Where the banner was dragged, { x, y } as fractions of the room around it, and { width, height } as scales of its
   * size. Null until then. */
  let placement = readPlacement(saved.placement ?? {});

  function readPlacement({ x, y, width, height }) {
    const isPlace = x <= 1 && y <= 1 && [x, y, width, height].every((value) => value >= 0 && Number.isFinite(value));
    return isPlace ? { x, y, width, height } : null;
  }

  /** The breaks of the last days, for the history: { at (ms), kind, how }, by the moment they started. */
  let pastBreaks = Array.isArray(saved.history) ? saved.history : [];
  /** When the break that's running started, or null if the history was off then or since. */
  let breakStart = null;

  const changedSettings = () =>
    Object.fromEntries(Object.entries(settings).filter(([key, value]) => !same(value, DEFAULTS[key])));

  function save() {
    try {
      localStorage.setItem(STORE, JSON.stringify({
        settings: changedSettings(), placement, history: pastBreaks, pauseEnd: timer.pauseEnd,
      }));
    } catch {
      // Without storage, everything lasts as long as the page.
    }
  }

  function set(changes) {
    settings = { ...settings, ...changes };
    applyLook();
    for (const running of [timer, preview?.timer]) running?.configure(settings, clock());
    if (!settings.keepHistory) breakStart = null;
    save();
    tick();
    refreshSettings();
  }

  function applyLook() {
    root.style.setProperty("--bradipo-accent", settings.accent);
    root.style.setProperty("--bradipo-glow", settings.glow);
    // As in BreakAccent.swift, the app's own accent makes a lighter banner than any other.
    root.style.setProperty("--bradipo-shade", settings.accent === "#92b4ca" ? "60%" : "80%");
  }

  // MARK: Timer

  /** A port of BreakTimer.swift. Times are in seconds, on a clock that the caller reads and hands in. */
  class BreakTimer {
    /** The break that's running: { kind, isByHand, cycleEnd }. Null between breaks. */
    current = null;
    /** How the last break ended: "full", "stop", "snooze" or "away". */
    lastEnd = null;
    snoozed = false;
    paused = false;
    /** When a timed pause ends, on the wall clock in milliseconds. */
    pauseEnd = null;
    outsideHours = false;
    /** What keeps a break from starting now: { kind: "meeting" | "app", name, isFullScreen }. */
    hold = null;
    #lastHold = null;
    #inGrace = false;
    #shortsTaken = 0;

    constructor(settings, now) {
      this.settings = settings;
      this.lastTick = now;
      this.#restartWork();
    }

    get kind() {
      return this.current?.kind ?? (this.shortsLeft === 0 ? "long" : "short");
    }

    /** The short breaks still to come before the long one. */
    get shortsLeft() {
      return Math.max(0, this.settings.shortsBeforeLong - this.#shortsTaken);
    }

    get heldBy() {
      if (this.current) return null;
      if (this.paused) return "pause";
      if (this.outsideHours) return "hours";
      return this.remaining === 0 ? this.hold?.kind ?? null : null;
    }

    get canStart() {
      return !this.current && !this.paused && !this.hold;
    }

    /** Null outside working hours, where a snoozed break waits for them. */
    get snoozeLength() {
      return this.outsideHours ? null : Math.min(this.settings.snooze, this.settings.work);
    }

    /** The other lengths that the arrow beside the snooze button lists. */
    get otherSnoozeLengths() {
      if (this.outsideHours) return [];
      return [20, 60, 120, 300, 600].filter((s) => s <= this.settings.work && s !== this.snoozeLength);
    }

    /** What's left of the countdown at `now`, which runs on from the last tick unless something holds it. */
    leftAt(now) {
      return this.heldBy ? this.remaining : Math.max(0, this.remaining - Math.max(0, now - this.lastTick));
    }

    /** Whether the break has run out by `now`, which the next tick finds. */
    isOver(now) {
      return Boolean(this.current) && this.leftAt(now) === 0;
    }

    /** `away` is how long nobody was there, if they just came back. */
    tick(now, { hold = null, outsideHours = false, away = 0 } = {}) {
      const wasHeld = this.heldBy;
      const left = this.leftAt(now);
      this.lastTick = now;
      this.hold = hold;
      this.outsideHours = outsideHours;
      if (away) {
        const wasBreak = Boolean(this.current);
        if (wasBreak) this.#end("away");
        // The kind is the one that's next now: ending the last short break of a cycle makes that the long one.
        const isLongBreak = this.kind === "long" && away >= this.settings.long;
        // Anything shorter than a break isn't a rest, so the countdown goes on from where it was.
        if (wasBreak || isLongBreak || away >= this.settings.short) this.#restartWork();
        if (!isLongBreak) return null;
        this.#shortsTaken = 0;
        return "long-break-away";
      }
      if (this.current) {
        this.remaining = left;
        if (left > 0) return null;
        this.#end("full");
        this.restart(now);
        return "finished";
      }
      if (outsideHours) {
        this.#restartWork();
        return null;
      }
      if (this.paused) return null;
      // A break that waits out its grace period was due already, so it's held again at once.
      if (hold && this.#inGrace) {
        this.remaining = 0;
        this.#inGrace = false;
      }
      if (!this.heldBy) {
        const wasDue = this.remaining === 0;
        if (!wasHeld) this.remaining = left;
        const grace = this.#lastHold === "app" ? this.settings.appGrace : this.settings.meetingGrace;
        if (wasDue && grace > 0) {
          this.#countFrom(Math.min(grace, this.settings.work));
          this.#inGrace = true;
        }
        if (this.remaining === 0) this.start(this.kind, false, now);
      }
      this.#lastHold = this.hold?.kind ?? this.#lastHold;
      return this.current ? "started" : null;
    }

    start(kind, isByHand, now) {
      if (!this.canStart) return false;
      const { shortsBeforeLong, longBreaks } = this.settings;
      this.current = { kind, isByHand, cycleEnd: kind === "long" ? Math.max(this.#shortsTaken, shortsBeforeLong) : null };
      this.#shortsTaken = kind === "short" && longBreaks ? this.#shortsTaken + 1 : 0;
      this.#countFrom(this.settings[kind]);
      this.lastTick = now;
      this.snoozed = false;
      return true;
    }

    stop(now) {
      if (!this.current) return;
      this.#end("stop");
      this.restart(now);
    }

    /** The break isn't counted, so one of the same kind comes back. */
    snooze(length, now) {
      if (!this.current) return;
      const { cycleEnd } = this.current;
      const snooze = this.outsideHours ? null : Math.min(length ?? this.settings.snooze, this.settings.work);
      this.#end("snooze");
      if (this.settings.longBreaks) this.#shortsTaken = cycleEnd ?? Math.max(0, this.#shortsTaken - 1);
      this.#countFrom(snooze ?? this.settings.work);
      this.snoozed = snooze !== null;
      this.lastTick = now;
    }

    /** Starts the break over during one, and the work interval otherwise, which also ends a pause. */
    restart(now) {
      if (this.current) this.remaining = this.span;
      else this.#restartWork();
      this.paused = false;
      this.pauseEnd = null;
      this.lastTick = now;
    }

    /** A pause during a break snoozes the break first. */
    pause(until, now) {
      this.snooze(null, now);
      this.remaining = this.leftAt(now);
      this.paused = true;
      this.pauseEnd = until;
      this.lastTick = now;
    }

    resume(now) {
      if (!this.paused) return;
      this.paused = false;
      this.pauseEnd = null;
      this.lastTick = now;
    }

    /** Taking time never starts or ends a break, so it needs more left than it takes. */
    canMove(seconds, now = this.lastTick) {
      if (!this.current && this.outsideHours) return false;
      const left = this.leftAt(now);
      return seconds < 0 ? left + seconds > 0 : (this.current ? this.span : left) + seconds <= LONGEST;
    }

    move(seconds, now) {
      if (!this.canMove(seconds, now)) return false;
      this.remaining = this.leftAt(now) + seconds;
      this.span += seconds;
      this.#inGrace = false;
      this.lastTick = now;
      return true;
    }

    configure(settings, now) {
      const workChanged = settings.work !== this.settings.work;
      this.settings = settings;
      if (workChanged && !this.current) {
        this.#restartWork();
        this.lastTick = now;
      }
      if (!settings.longBreaks) {
        this.#shortsTaken = 0;
        if (this.current) this.current.cycleEnd = null;
      }
    }

    #end(how) {
      this.current = null;
      this.lastEnd = how;
    }

    #restartWork() {
      this.#countFrom(this.settings.work);
      this.snoozed = false;
    }

    /** `span` is the length of the countdown that `remaining` is what's left of. */
    #countFrom(length) {
      this.remaining = length;
      this.span = length;
      this.#inGrace = false;
    }
  }

  // MARK: Working hours

  const DAY = 24 * 60;
  const WEEKDAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

  /** A block that ends at or before its start runs into the next day. */
  const blockLength = ([start, end]) => (end > start ? end - start : end - start + DAY);

  /** How many minutes ago each block of the week last began, and how long it lasts. */
  function blocksAt(date) {
    const minute = date.getDay() * DAY + date.getHours() * 60 + date.getMinutes();
    return settings.hours.flatMap((blocks, day) => blocks.map((block) => ({
      ago: (minute - day * DAY - block[0] + 7 * DAY) % (7 * DAY), length: blockLength(block),
    })));
  }

  const isOutsideHours = (date) => settings.hoursOnly && !blocksAt(date).some(({ ago, length }) => ago < length);

  function nextStart(date) {
    const minutes = Math.min(...blocksAt(date).map(({ ago }) => 7 * DAY - ago));
    return new Date(date.getFullYear(), date.getMonth(), date.getDate(), date.getHours(), date.getMinutes() + minutes);
  }

  // MARK: Words

  const timeOfDay = (date) => date.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });

  /** "9:00", "tomorrow at 9:00" or "Monday at 9:00", for a moment in the week to come. */
  function dayAndTime(moment, now = new Date()) {
    const midnight = (date) => new Date(date.getFullYear(), date.getMonth(), date.getDate());
    const days = Math.round((midnight(moment) - midnight(now)) / 864e5);
    const time = timeOfDay(moment);
    if (days === 0) return time;
    if (days === 1) return `tomorrow at ${time}`;
    const day = days < 7 ? WEEKDAYS[moment.getDay()] : moment.toLocaleDateString("en-GB", { day: "numeric", month: "long" });
    return `${day} at ${time}`;
  }

  /** "2 min", "20 sec" or "7 min 30 sec". */
  function lengthTitle(length) {
    const minutes = Math.floor(length / 60), seconds = length % 60;
    return [minutes && `${minutes} min`, seconds && `${seconds} sec`].filter(Boolean).join(" ");
  }

  /** "4 minutes, 47 seconds", as a screen reader could take "4:47" for a time of day. */
  function spokenLength(length) {
    const count = (n, unit) => `${n} ${unit}${n === 1 ? "" : "s"}`;
    const minutes = Math.floor(length / 60), seconds = length % 60;
    return [minutes && count(minutes, "minute"), (seconds || !minutes) && count(seconds, "second")]
      .filter(Boolean).join(", ");
  }

  /** "4:47", or "04:47" for a countdown that started with two digits of minutes, so that its width stays. */
  function clockTime(timer) {
    const seconds = Math.ceil(timer.remaining);
    const minutes = String(Math.floor(seconds / 60));
    const long = (timer.current ? timer.span : timer.settings.work) >= 600;
    return `${long ? minutes.padStart(2, "0") : minutes}:${String(seconds % 60).padStart(2, "0")}`;
  }

  const breakTitle = (kind) => (kind === "short" ? "Short break" : "Long break");

  const holdDescription = ({ kind, name, isFullScreen }) =>
    `${name} is ${kind === "meeting" ? "using the mic" : isFullScreen ? "in full screen" : "in front"}`;

  /** What the timer is counting down to, or what holds it. */
  function statusLine() {
    const title = breakTitle(timer.kind);
    switch (timer.heldBy) {
      case "pause":
        return timer.pauseEnd ? `Reminders paused until ${dayAndTime(new Date(timer.pauseEnd))}` : "Reminders paused";
      case "hours": return `Outside working hours · Back ${dayAndTime(nextStart(new Date())).replace(/^(?=\d)/, "at ")}`;
      case "meeting":
      case "app": return `${title} due · ${holdDescription(timer.hold)}`;
    }
    if (timer.current) return title;
    return timer.snoozed ? `${title} snoozed` : `Until ${title.toLowerCase()}`;
  }

  /** Under the break action: where it stands in the cycle, or what keeps it from starting. */
  function breakActionSubtitle() {
    if (!timer.current && !timer.paused && timer.hold) return holdDescription(timer.hold);
    const left = timer.shortsLeft;
    if (!settings.longBreaks) return "";
    if (timer.kind === "long") {
      return timer.current ? `Next cycle · ${left} short break${left === 1 ? "" : "s"}` : "";
    }
    return left === 0 ? "Long break next" : `${left} before the long break`;
  }

  const spokenTime = ({ remaining }) => `${spokenLength(Math.ceil(remaining))} remaining`;
  const spokenStatus = () => (timer.heldBy ? statusLine() : `${statusLine()}, ${spokenTime(timer)}`);

  /** Has a screen reader say `text`, without moving the focus. */
  const announcer = el("div.bradipo-announcer", { role: "status" });
  function say(text) {
    // Said again, the same text would be no change.
    announcer.textContent = announcer.textContent === text ? `${text}\u00a0` : text;
  }

  // MARK: Running

  /** Unlike the clock on the wall, nobody can set this one. */
  const clock = () => performance.now() / 1000;

  const timer = new BreakTimer(settings, clock());
  /** A preview of a break runs on a timer of its own, and nothing but the break screen knows of it. */
  let preview = null;
  let phrase = "";
  const lastPhrase = {};
  let nextTick;
  let lastTick = Date.now();

  /** What the visitor pretends is going on, as a web page sees neither the microphone nor the app in front. */
  let pretending = null;
  const DEFAULT_FRONT_APP = "Chess";
  const call = () => ({ kind: "meeting", name: "FaceTime" });
  const frontApp = () => {
    const [name] = settings.holdingApps;
    return { kind: "app", name: name ?? DEFAULT_FRONT_APP, isFullScreen: settings.deferFullScreen && !name };
  };

  function holdNow() {
    if (!pretending) return null;
    const { kind, name, isFullScreen } = pretending;
    if (kind === "meeting") return settings.deferMeetings && !settings.ignoredApps.includes(name) ? pretending : null;
    if (settings.holdingApps.includes(name)) return { kind, name };
    return settings.deferFullScreen && isFullScreen ? pretending : null;
  }

  function pickPhrase(kind) {
    const phrases = settings[`${kind}Phrases`].split("\n").map((line) => line.trim()).filter(Boolean);
    const others = phrases.filter((line) => line !== lastPhrase[kind]);
    return others[Math.floor(Math.random() * others.length)] ?? phrases[0] ?? breakTitle(kind);
  }

  /** Every change to the timer goes through here, so that a break that starts or ends is noticed whatever did it. */
  function change(how) {
    const before = timer.current;
    const result = how(timer, clock());
    if (timer.current === before) return result;
    if (before) breakEnded(before.kind, timer.lastEnd);
    if (timer.current) breakStarted(timer.current);
    // An open list, of lengths to pause or to snooze for, is for the phase before.
    closeLengths(true);
    bannerControls.closeList(true);
    refreshSettings();
    return result;
  }

  function breakStarted({ kind, isByHand }) {
    preview = null;
    breakStart = settings.keepHistory ? Date.now() : null;
    phrase = pickPhrase(kind);
    lastPhrase[kind] = phrase;
    say(phrase === breakTitle(kind) ? phrase : `${breakTitle(kind)}. ${phrase}`);
    if (!isByHand && settings.startSound) play(settings.startSoundName);
  }

  function breakEnded(kind, how) {
    if (breakStart) setHistory([...pastBreaks, { at: breakStart, kind, how }]);
    say(`${breakTitle(kind)} ${how === "snooze" ? "snoozed" : "over"}`);
    if (how === "full" && settings.endSound) play(settings.endSoundName);
  }

  /** Runs with each second that a countdown shows, or as soon after it as a tab in the background is let to. */
  function tick() {
    clearTimeout(nextTick);
    const wall = Date.now();
    // Nothing keeps a page from ticking this long but a Mac that slept, or a page that was put away.
    const gap = (wall - lastTick) / 1000;
    const away = gap > 120 ? gap : 0;
    lastTick = wall;
    if (timer.pauseEnd && wall >= timer.pauseEnd) change((timer, now) => timer.resume(now));
    const happened = change((timer, now) =>
      timer.tick(now, { hold: holdNow(), outsideHours: isOutsideHours(new Date()), away }));
    if (happened === "long-break-away" && settings.keepHistory) {
      setHistory([...pastBreaks, { at: wall - away * 1000, kind: "long", how: "counted" }]);
    }
    if (today !== dayStart(0)) {
      today = dayStart(0);
      setHistory(pastBreaks);
    }
    if (preview && (away || preview.timer.tick(clock()) === "finished")) endPreview();
    render();
    const waits = [timer, preview?.timer].filter((running) => running && !running.heldBy)
      .map(({ remaining }) => remaining - Math.ceil(remaining) + 1);
    nextTick = setTimeout(tick, Math.min(1, ...waits) * 1000);
  }

  /** From a click or a key. One that lands between the end of a break and the tick that finds it changes nothing. */
  function act(how) {
    const result = change((timer, now) => !timer.isOver(now) && how(timer, now));
    tick();
    save();
    return result;
  }

  const stopBreak = () => act((timer, now) => timer.stop(now));
  const snooze = (length = null) => act((timer, now) => timer.snooze(length, now));

  function restart() {
    act((timer, now) => timer.restart(now));
    say(spokenTime(timer));
  }

  function addTime(seconds) {
    if (act((timer, now) => timer.move(seconds, now))) say(spokenTime(timer));
  }

  /** For `minutes`, rounded up to the whole minute so that it ends as the clock shows, or until resumed. */
  function pause(minutes) {
    pauseUntil(minutes ? Math.ceil(Date.now() / 6e4 + minutes) * 6e4 : null);
  }

  const pauseUntil = (end) => act((timer, now) => timer.pause(end, now));
  const resume = () => act((timer, now) => timer.resume(now));

  function pretend(what) {
    pretending = what;
    if (what?.kind === "app" && !holdNow()) set({ holdingApps: [what.name] });
    tick();
    // Soon enough to see the break wait, instead of twenty minutes from now.
    if (what && !timer.current) {
      act((timer, now) => { if (!timer.heldBy && timer.leftAt(now) > 5) timer.move(5 - timer.leftAt(now), now); });
    }
    refreshSettings();
  }

  function startPreview() {
    if (timer.current || preview) return;
    preview = { timer: new BreakTimer(settings, clock()), phrase: pickPhrase("short") };
    preview.timer.start("short", true, clock());
    say(`Short break. ${preview.phrase}`);
    tick();
    refreshSettings();
  }

  function endPreview() {
    if (!preview) return;
    preview = null;
    render();
    refreshSettings();
  }

  const togglePreview = () => (preview ? endPreview() : startPreview());

  // MARK: History

  const HISTORY_DAYS = 7;
  const OUTCOMES = {
    full: "Ran their full length", stop: "Stopped", snooze: "Snoozed", away: "Ended by time away",
    counted: "Long breaks counted from time away",
  };

  /** The day at the last tick, as the oldest breaks go when another begins, also while the history is off. */
  let today = null;

  /** The start of the day that many days ago. */
  function dayStart(daysAgo) {
    const now = new Date();
    return new Date(now.getFullYear(), now.getMonth(), now.getDate() - daysAgo).getTime();
  }

  /** Keeps what `breaks` has for the days that the settings list. */
  function setHistory(breaks) {
    pastBreaks = breaks.filter(({ at }) => at >= dayStart(HISTORY_DAYS - 1));
    save();
    refreshSettings();
  }

  // MARK: Sounds

  /** Short stand-ins for the macOS alert sounds, under their names: the wave, how long each note rings, the time from
   * one note to the next, and the notes in hertz. A pair slides from one pitch to the other. */
  const SOUNDS = {
    Boop: ["sine", 0.25, 0, 660], Breeze: ["triangle", 0.6, 0, [880, 440]], Bubble: ["sine", 0.12, 0, [300, 900]],
    Crystal: ["sine", 1.4, 0, 1568, 2349], Funky: ["square", 0.18, 0.09, 196, 233],
    Heroine: ["triangle", 0.6, 0.1, 523, 659, 784], Jump: ["square", 0.1, 0.11, [140, 230], [140, 230]],
    Mezzo: ["sawtooth", 0.5, 0, 110, 165], Pebble: ["sine", 0.3, 0, [900, 600]], Pluck: ["triangle", 0.6, 0, 196, 392],
    Pong: ["square", 0.08, 0.12, 440, 440, 440], Sonar: ["sine", 1.3, 0, 1245],
    Sonumi: ["triangle", 0.4, 0.12, 880, 659], Submerge: ["sine", 1.1, 0, [330, 220], 110],
  };
  let audio;

  function play(name) {
    // A browser only lets a page play sound once someone has clicked or typed on it.
    if (navigator.userActivation && !navigator.userActivation.hasBeenActive) return;
    audio ??= new AudioContext();
    audio.resume();
    const [wave, ring, gap, ...notes] = SOUNDS[name] ?? SOUNDS.Crystal;
    notes.forEach((note, index) => {
      const [from, to = from] = [note].flat();
      const start = audio.currentTime + 0.02 + index * gap;
      const oscillator = new OscillatorNode(audio, { type: wave, frequency: from });
      const volume = new GainNode(audio, { gain: 0 });
      oscillator.frequency.exponentialRampToValueAtTime(to, start + ring);
      volume.gain.setValueAtTime(0, start);
      volume.gain.linearRampToValueAtTime(0.12, start + 0.01);
      volume.gain.exponentialRampToValueAtTime(0.0001, start + ring);
      oscillator.connect(volume).connect(audio.destination);
      oscillator.start(start);
      oscillator.stop(start + ring);
    });
  }

  // MARK: Rendering

  function render() {
    renderStatusItem();
    if (!menu.hidden) renderMenu();
    const shown = preview ?? (timer.current ? { timer, phrase } : null);
    renderBreak(shown);
    if (shown) root.dataset.break = shown.timer.kind;
    else delete root.dataset.break;
    renderNotes();
  }

  // MARK: Keyboard and lists

  /** Moves the focus through `items` as the arrow keys do in a menu. Returns whether the key was one of them. */
  function moveFocus(event, items, previous = "ArrowUp", next = "ArrowDown") {
    const at = items.indexOf(document.activeElement);
    const to = { [previous]: at > 0 ? at - 1 : items.length - 1, [next]: (at + 1) % items.length, Home: 0,
      End: items.length - 1 }[event.key];
    if (to === undefined || !items.length) return false;
    event.preventDefault();
    items[to].focus({ preventScroll: true });
    return true;
  }

  const usable = (parent, selector) =>
    [...parent.querySelectorAll(selector)].filter((node) => !node.disabled && node.offsetParent);

  /** Makes `opener` open a short list of lengths next to it, as the arrows beside pause and snooze do. Each time it
   * opens, `contents` returns its title, then the lengths as [title, action], and `places` returns where it can go, as
   * [left, top] in the window, best first. Returns a function that closes it. */
  function opensList(opener, contents, places) {
    // The empty title keeps the banner's from showing on the lengths.
    const list = el("div.bradipo-list", { role: "menu", title: "", hidden: true });
    opener.setAttribute("aria-haspopup", "menu");
    opener.setAttribute("aria-expanded", "false");
    opener.after(list);

    function close(returnFocus = false) {
      if (list.hidden) return;
      list.hidden = true;
      opener.setAttribute("aria-expanded", "false");
      removeEventListener("pointerdown", closeOutside, true);
      removeEventListener("resize", place);
      if (returnFocus) opener.focus({ preventScroll: true });
    }
    const closeOutside = (event) => {
      if (!list.contains(event.target) && !opener.contains(event.target)) close();
    };
    function place() {
      const { offsetWidth: width, offsetHeight: height } = list, all = places(width, height);
      const [left, top] = all.find(([left, top]) =>
        left >= 0 && left + width <= root.clientWidth && top >= 0 && top + height <= innerHeight) ?? all.at(-1);
      const parent = list.offsetParent.getBoundingClientRect();
      list.style.left = `${clamp(left, 0, Math.max(0, root.clientWidth - width)) - parent.left}px`;
      list.style.top = `${clamp(top, 0, Math.max(0, innerHeight - height)) - parent.top}px`;
    }

    opener.addEventListener("click", () => {
      if (!list.hidden) return close();
      const [title, ...items] = contents();
      list.setAttribute("aria-label", title);
      list.replaceChildren(el("div.bradipo-list-title", { "aria-hidden": "true" }, title), ...items.map(([name, run]) =>
        button("button.bradipo-list-item", {
          role: "menuitem", tabIndex: -1, onclick: () => { close(true); run(); },
          onpointermove: (event) => event.currentTarget.focus({ preventScroll: true }),
        }, name)));
      list.hidden = false;
      // Or it stays scrolled from the last time.
      list.scrollTop = 0;
      place();
      opener.setAttribute("aria-expanded", "true");
      list.querySelector("button").focus({ preventScroll: true });
      addEventListener("pointerdown", closeOutside, true);
      addEventListener("resize", place);
    });
    list.addEventListener("keydown", (event) => {
      if (event.key === "Tab") return close(true);
      if (event.key === "Escape" || event.key === "ArrowLeft") {
        event.preventDefault();
        close(true);
      } else if (moveFocus(event, usable(list, "button"))) reveal(document.activeElement, list);
      event.stopPropagation();
    });
    return close;
  }

  // MARK: Status item

  const statusTime = el("span.bradipo-status-time");
  const statusHold = el("span.bradipo-status-hold");
  const statusItem = button("button.bradipo-status", {
    "aria-haspopup": "menu", "aria-expanded": "false", "aria-controls": "bradipo-menu",
    // A click without a pointer comes from the keyboard.
    onclick: (event) => { if (menu.hidden) openMenu(event.detail === 0); else closeMenu(); },
    onkeydown: (event) => {
      if (event.key !== "ArrowDown") return;
      event.preventDefault();
      openMenu(true);
    },
  }, el("span.bradipo-sloth"), statusTime, statusHold);

  function showsCountdown() {
    const near = !timer.heldBy || timer.heldBy === "meeting" || timer.heldBy === "app";
    return { always: true, nearBreaks: timer.current || (near && timer.remaining <= 60), duringBreaks: timer.current,
      never: false }[settings.menuBar];
  }

  /** The status in the label of the status item. */
  let labelledLine;

  function renderStatusItem() {
    const { heldBy } = timer, time = clockTime(timer);
    const holdIcon = {
      pause: "status-pause.fill", hours: "status-moon.fill",
      meeting: "status-hourglass.bottomhalf.filled", app: "status-hourglass.bottomhalf.filled",
    }[heldBy];
    statusItem.dataset.face = showsCountdown() ? "countdown" : "sloth";
    statusItem.toggleAttribute("data-held", Boolean(heldBy));
    setText(statusTime, heldBy ? time.replace(":", " ") : time);
    if (holdIcon) setIcon(statusHold, holdIcon);
    else statusHold.replaceChildren();
    // In the colon's place, which is left of the middle in 4:47.
    statusHold.toggleAttribute("data-short", time.length === 4);
    // With the focus, a label that changes each second would have a screen reader read it each second.
    const line = statusLine();
    if (document.activeElement !== statusItem || line !== labelledLine) {
      labelledLine = line;
      statusItem.setAttribute("aria-label", `bradipo, ${spokenStatus()}`);
    }
  }

  // MARK: Menu

  const menuButton = (title, iconName, onclick) =>
    button("button.bradipo-segment", { role: "menuitem", tabIndex: -1, "aria-label": title, title, onclick }, icon(iconName));
  const menuItem = (title, shortcut, run) =>
    button("button.bradipo-menu-item", {
      role: "menuitem", tabIndex: -1,
      onclick: () => { closeMenu(true); run(); },
      onpointermove: (event) => event.currentTarget.focus({ preventScroll: true }),
    }, el("span", {}, title), shortcut && el("kbd", { "aria-hidden": "true" }, shortcut));
  const separator = () => el("div.bradipo-menu-separator", { role: "separator" });

  const menuTime = el("span.bradipo-menu-time", { "aria-hidden": "true" });
  const menuStatus = el("div.bradipo-menu-status", { "aria-hidden": "true" });
  const menuSubtitle = el("small");
  const minus = menuButton("Remove a minute", "menu-minus", () => addTime(-60));
  const plus = menuButton("Add a minute", "menu-plus", () => addTime(60));
  const toggle = menuButton("Pause Reminders", "menu-pause.fill", () =>
    (timer.current ? snooze() : timer.paused ? resume() : pause()));
  const lengths = menuButton("Pause duration", "menu-chevron.down");
  const menuTimer = el("div.bradipo-menu-timer", { role: "group" }, menuTime,
    el("span.bradipo-capsule", {}, minus, plus, menuButton("Restart Timer", "menu-arrow.counterclockwise", restart)),
    el("span.bradipo-capsule", {}, toggle, lengths));
  const breakAction = menuItem("", null, () =>
    (timer.current ? stopBreak() : act((timer, now) => timer.start(timer.kind, true, now))));
  breakAction.append(menuSubtitle);
  const longBreak = menuItem("Take a Long Break Early", null, () =>
    act((timer, now) => timer.start("long", true, now)));
  const menu = el("div.bradipo-menu", { id: "bradipo-menu", role: "menu", "aria-label": "bradipo", tabIndex: -1, hidden: true },
    menuTimer, menuStatus, separator(), breakAction, longBreak, separator(),
    menuItem("Settings…", "⌘ ,", openSettings), separator(),
    menuItem("Quit bradipo", "⌘Q", quit));

  const closeLengths = opensList(lengths, () => (timer.current ? snoozeList(timer, snooze) : [
    "Pause Reminders",
    ["For 30 Minutes", () => { closeMenu(true); pause(30); }],
    ["For 1 Hour", () => { closeMenu(true); pause(60); }],
    ["For 2 Hours", () => { closeMenu(true); pause(120); }],
    ["For 4 Hours", () => { closeMenu(true); pause(240); }],
    ["Until…", () => { closeMenu(true); askForPauseEnd(); }],
  ]), (width) => {
    const { left, right, top } = menu.getBoundingClientRect(), arrow = lengths.getBoundingClientRect();
    return [[right - 5, top], [left - width + 5, top], [arrow.right - width, arrow.bottom + 4]];
  });

  const snoozeList = (timer, snooze) => ["Snooze for",
    ...timer.otherSnoozeLengths.map((length) => [lengthTitle(length), () => { closeMenu(true); snooze(length); }])];

  function renderMenu() {
    const { heldBy } = timer;
    const kind = timer.kind === "short" ? "Short Break" : "Long Break";
    setText(menuTime, clockTime(timer));
    menuTime.toggleAttribute("data-held", Boolean(heldBy));
    // The break action names the break that's next, so the status only shows during a break, a snooze or a hold.
    menuStatus.hidden = !timer.current && !heldBy && !timer.snoozed;
    setText(menuStatus, statusLine());
    menuTimer.setAttribute("aria-label", spokenStatus());
    minus.disabled = !timer.canMove(-60);
    plus.disabled = !timer.canMove(60);

    const [name, title, help] = timer.current
      ? ["menu-zzz", `Snooze ${kind}`, timer.snoozeLength ? `Snooze ${lengthTitle(timer.snoozeLength)}` : "Snooze until working hours"]
      : timer.paused ? ["menu-play.fill", "Resume Reminders"] : ["menu-pause.fill", "Pause Reminders"];
    setIcon(toggle, name);
    toggle.setAttribute("aria-label", title);
    toggle.title = help ?? title;
    lengths.title = timer.current ? "Snooze for another length" : "Pause duration";
    lengths.setAttribute("aria-label", lengths.title);
    lengths.hidden = Boolean(timer.current) && !timer.otherSnoozeLengths.length;

    setText(breakAction.firstElementChild, timer.current ? `Stop ${kind}` : `Take a ${kind}`);
    setText(menuSubtitle, breakActionSubtitle());
    breakAction.disabled = !timer.current && !timer.canStart;
    longBreak.hidden = Boolean(timer.current) || !settings.longBreaks || timer.kind === "long";
    longBreak.disabled = !timer.canStart;
    // A button that's greyed out or gone would keep the keys to itself.
    const focused = document.activeElement;
    if (menu.contains(focused) && (focused.disabled || focused.hidden)) menu.focus({ preventScroll: true });
  }

  function openMenu(byKeyboard = false) {
    menu.hidden = false;
    menu.scrollTop = 0;
    statusItem.setAttribute("aria-expanded", "true");
    tick();
    placeMenu();
    (byKeyboard ? usable(menu, "button")[0] : menu).focus({ preventScroll: true });
    addEventListener("pointerdown", closeMenuOutside, true);
    addEventListener("resize", placeMenu);
  }

  function closeMenu(returnFocus = false) {
    if (menu.hidden) return;
    closeLengths();
    menu.hidden = true;
    statusItem.setAttribute("aria-expanded", "false");
    removeEventListener("pointerdown", closeMenuOutside, true);
    removeEventListener("resize", placeMenu);
    if (returnFocus) statusItem.focus({ preventScroll: true });
  }

  function closeMenuOutside(event) {
    if (!menu.contains(event.target) && !statusItem.contains(event.target)) closeMenu();
  }

  /** Below the status item, and always inside the window. */
  function placeMenu() {
    const { left, bottom } = statusItem.getBoundingClientRect();
    menu.style.left = `${clamp(left, 8, Math.max(8, root.clientWidth - menu.offsetWidth - 8))}px`;
    menu.style.top = `${bottom + 4}px`;
    menu.style.maxHeight = `${innerHeight - bottom - 4}px`;
  }

  menu.addEventListener("keydown", (event) => {
    if (event.key === "Escape") {
      event.preventDefault();
      closeMenu(true);
    } else if (event.key === "Tab") {
      // The focus goes on from the status item.
      closeMenu(true);
    } else {
      // The buttons beside the countdown are one stop on the way down, and the side arrows move along them.
      const row = usable(menuTimer, ".bradipo-segment");
      const inRow = row.includes(document.activeElement);
      if (inRow && event.key.match(/^Arrow(Left|Right)$/)) moveFocus(event, row, "ArrowLeft", "ArrowRight");
      else moveFocus(event, [inRow ? document.activeElement : row[0], ...usable(menu, ".bradipo-menu-item")]);
      reveal(document.activeElement, menu);
    }
  });
  menu.addEventListener("pointerleave", (event) => {
    if (event.pointerType === "mouse" && document.activeElement?.matches(".bradipo-menu-item")) menu.focus({ preventScroll: true });
  });

  function quit() {
    ask({
      title: "Here, bradipo quits when you close the page",
      text: "The app stays in your menu bar until you quit it there.",
      confirm: "Get the App", cancel: "Not Now",
    }).then((answer) => {
      if (answer) document.getElementById("install").scrollIntoView({ behavior: reducesMotion() ? "auto" : "smooth" });
    });
  }

  // MARK: Alerts

  /** An alert, with an optional field. Resolves to the field's value, or true without one, or null if it's cancelled. */
  function ask({ title, text = "", field = null, confirm, cancel = "Cancel", destructive = false }) {
    return new Promise((resolve) => {
      const heading = el("strong.bradipo-dialog-title", { id: newId() }, title);
      const accept = () => { dialog.close(); resolve(field ? field.value : true); };
      const dialog = el("dialog.bradipo-dialog", {
        "aria-labelledby": heading.id, "data-single": cancel ? null : "",
        onclose: () => { dialog.remove(); resolve(null); },
      }, el("img.bradipo-dialog-icon", { src: `${IMAGES}app-icon.svg`, alt: "" }), heading,
      text && el("p.bradipo-dialog-text", {}, ...rich(text)), field,
      el("div.bradipo-dialog-buttons", {},
        cancel && button("button.bradipo-button", { onclick: () => dialog.close() }, cancel),
        button(`button.bradipo-button.${destructive ? "bradipo-destructive" : "bradipo-primary"}`,
          { autofocus: !field && !destructive, onclick: accept }, confirm)));
      field?.setAttribute("aria-labelledby", heading.id);
      field?.addEventListener("keydown", (event) => {
        if (event.key !== "Enter") return;
        // Or the same press would go on to the button that opened the alert, which gets the focus back.
        event.preventDefault();
        accept();
      });
      document.body.append(dialog);
      dialog.showModal();
    });
  }

  function askForPauseEnd() {
    const local = (date) => new Date(date - date.getTimezoneOffset() * 6e4).toISOString().slice(0, 16);
    const nextHour = new Date();
    nextHour.setHours(nextHour.getHours() + 1, 0, 0, 0);
    const field = el("input.bradipo-field", {
      type: "datetime-local", min: local(new Date()), value: local(new Date(timer.pauseEnd ?? nextHour)),
    });
    ask({ title: "Pause reminders until", field, confirm: "Pause" }).then((value) => {
      const end = value ? new Date(value).getTime() : NaN;
      if (end > Date.now()) pauseUntil(end);
    });
  }

  // MARK: Break screen

  const glow = el("div.bradipo-glow", { "aria-hidden": "true", hidden: true });
  const bannerPhrase = el("span.bradipo-phrase");
  const bannerTime = el("span.bradipo-banner-time");
  const bannerControls = makeControls();
  const banner = el("div.bradipo-banner", {
    role: "group", title: "Drag an edge or corner to resize. Drag the center to move.", hidden: true,
  }, el("div.bradipo-tide", { "aria-hidden": "true" }),
  el("div.bradipo-banner-label", {}, el("img.bradipo-avatar", { src: `${IMAGES}logo.svg`, alt: "", draggable: false }),
    el("div.bradipo-banner-middle", {}, bannerPhrase, bannerControls.node), bannerTime));
  opensControls();
  const endDrag = canBeDragged();

  /** The break or the preview that's `shown`, or neither. */
  function renderBreak(shown) {
    const hasFocus = banner.contains(document.activeElement);
    glow.hidden = !(shown || isPreviewingGlow) || settings.glow === 0;
    banner.hidden = !shown || !settings.banner;
    if (banner.hidden) {
      bannerControls.closeList();
      endDrag();
      banner.removeAttribute("data-open");
      // Stop pressed with the keyboard takes its own button away.
      if (hasFocus) focusedBeforeBanner?.focus({ preventScroll: true });
      return;
    }
    const { timer, phrase } = shown;
    banner.setAttribute("aria-label", breakTitle(timer.kind));
    setText(bannerPhrase, phrase);
    setText(bannerTime, clockTime(timer));
    // Where the tide is at the next tick, which CSS moves it to in a second.
    banner.style.setProperty("--bradipo-left", Math.max(0, (timer.remaining - 1) / timer.span));
    bannerControls.update(timer);
    placeBanner();
  }

  /** What the banner's buttons do, to the break or to the preview it shows. */
  const bannerAct = {
    snooze: (length) => (preview ? endPreview() : snooze(length)),
    stop: () => (preview ? endPreview() : stopBreak()),
    move: (seconds) => (preview ? movePreview((timer, now) => timer.move(seconds, now)) : addTime(seconds)),
    restart: () => (preview ? movePreview((timer, now) => timer.restart(now)) : restart()),
  };

  function movePreview(how) {
    if (!preview.timer.isOver(clock())) how(preview.timer, clock());
    tick();
    if (preview) say(spokenTime(preview.timer));
  }

  function makeControls() {
    const segment = (title, iconName, onclick, attributes) =>
      button("button.bradipo-segment", { "aria-label": title, title, onclick, ...attributes }, icon(iconName));
    const snoozeTitle = el("span");
    const snoozeButton = button("button.bradipo-segment", { "data-do": "snooze", onclick: () => bannerAct.snooze() },
      icon("banner-zzz"), snoozeTitle);
    const arrow = segment("Snooze for another length", "banner-chevron.down", null, { "data-do": "snooze-for" });
    const stop = button("button.bradipo-stop", { onclick: () => bannerAct.stop() }, "Stop");
    const minus = segment("Remove a minute", "banner-minus", () => bannerAct.move(-60));
    const plus = segment("Add a minute", "banner-plus", () => bannerAct.move(60));
    const node = el("div.bradipo-banner-controls", {},
      el("span.bradipo-capsule", {}, snoozeButton, arrow), stop,
      el("span.bradipo-capsule", {}, minus, plus,
        segment("Restart Timer", "banner-arrow.counterclockwise", () => bannerAct.restart())));
    const closeList = opensList(arrow, () => snoozeList(preview?.timer ?? timer, (length) => bannerAct.snooze(length)), (_, height) => {
      const { left } = snoozeButton.getBoundingClientRect(), { top, bottom } = arrow.getBoundingClientRect();
      return [[left, bottom + 6], [left, top - height - 6]];
    });
    return {
      node,
      closeList,
      update(timer) {
        const length = timer.snoozeLength;
        setText(snoozeTitle, length ? `Snooze ${lengthTitle(length)}` : "Snooze");
        snoozeButton.setAttribute("aria-label", length ? `Snooze for ${spokenLength(length)}` : "Snooze until working hours");
        stop.setAttribute("aria-label", timer.kind === "short" ? "End short break" : "End long break");
        arrow.hidden = !timer.otherSnoozeLengths.length;
        minus.disabled = !timer.canMove(-60);
        plus.disabled = !timer.canMove(60);
      },
    };
  }

  let focusedBeforeBanner = null;

  /** The controls take the phrase's place while the pointer or the focus is on the banner, or after a tap on it. */
  function opensControls() {
    const open = () => banner.setAttribute("data-open", "");
    const close = () => {
      const isUsed = banner.contains(document.activeElement) && document.activeElement.matches(":focus-visible");
      if (!isUsed && !banner.querySelector(".bradipo-list:not([hidden])")) banner.removeAttribute("data-open");
    };
    // Moving, as a banner that comes up under a pointer at rest shows its phrase.
    banner.addEventListener("pointermove", (event) => { if (event.pointerType === "mouse") open(); });
    banner.addEventListener("pointerleave", (event) => { if (event.pointerType === "mouse") close(); });
    // Quick clicks that begin on the phrase and stay in their place, such as a double click, are all meant for it, and not
    // for the buttons that the first of them brings up.
    let clickOnPhrase = null;
    banner.addEventListener("click", (event) => {
      const isRepeat = clickOnPhrase && event.timeStamp - clickOnPhrase.timeStamp < 500
        && Math.hypot(event.clientX - clickOnPhrase.clientX, event.clientY - clickOnPhrase.clientY) < 30;
      if (isRepeat) event.stopPropagation();
      clickOnPhrase = isRepeat || !banner.hasAttribute("data-open") ? event : null;
      open();
    }, true);
    addEventListener("pointerdown", (event) => { if (!banner.contains(event.target)) close(); });
    banner.addEventListener("focusin", (event) => {
      if (event.relatedTarget && !banner.contains(event.relatedTarget)) focusedBeforeBanner = event.relatedTarget;
      open();
    });
    banner.addEventListener("focusout", (event) => { if (!banner.contains(event.relatedTarget)) setTimeout(close); });
  }

  let isPreviewingGlow = false;
  let glowPreviewEnd;
  let isGlowSliderHeld = false;

  /** Shows the glow for a change of its color or intensity, until a second after the last one or after its slider is let go. */
  function previewGlow() {
    isPreviewingGlow = true;
    clearTimeout(glowPreviewEnd);
    if (!isGlowSliderHeld) glowPreviewEnd = setTimeout(() => { isPreviewingGlow = false; render(); }, 1000);
  }
  for (const type of ["pointerup", "pointercancel"]) {
    addEventListener(type, () => {
      if (!isGlowSliderHeld) return;
      isGlowSliderHeld = false;
      if (isPreviewingGlow) previewGlow();
    }, true);
  }

  // MARK: Banner placement

  /* A port of BreakCardPlacement.swift. A frame is { x, y, width, height } in the window, from its top left corner. */

  const BANNER_HEIGHT = 58;
  /** How wide the banner is before anyone resizes it, which depends on what it says and on whether snooze has its arrow. */
  let bannerWidth = 0;
  let measuredWords;

  /** The part of the window that the banner can be in. */
  const bannerRoom = () => ({ width: root.clientWidth, height: innerHeight });

  /** Where the banner is with `saved`, a placement, or without one: centered, close to the bottom. */
  function bannerFrame(saved = placement) {
    const room = bannerRoom();
    // Small enough to fit, but no smaller than what's readable if it fits.
    const length = (natural, scale, most) => Math.min(most, natural * Math.max(0.75, scale));
    const width = length(bannerWidth, saved?.width ?? 1, room.width);
    const height = length(BANNER_HEIGHT, saved?.height ?? 1, room.height);
    const free = { x: room.width - width, y: room.height - height };
    return {
      x: saved ? saved.x * free.x : Math.round(free.x / 2), y: saved ? saved.y * free.y : Math.max(0, free.y - 22),
      width, height,
    };
  }

  function placeBanner() {
    const middle = bannerPhrase.parentNode, words = middle.textContent + middle.querySelector('[data-do="snooze-for"]').hidden;
    if (words !== measuredWords) {
      measuredWords = words;
      banner.style.setProperty("--bradipo-scale", 1);
      banner.style.setProperty("--width", "max-content");
      banner.removeAttribute("data-stretched");
      bannerWidth = Math.ceil(parseFloat(getComputedStyle(banner).width));
      banner.style.setProperty("--natural", bannerWidth);
    }
    const frame = bannerFrame();
    for (const [name, length] of Object.entries(frame)) banner.style.setProperty(`--${name}`, `${length}px`);
    const across = frame.width / bannerWidth, down = frame.height / BANNER_HEIGHT;
    banner.style.setProperty("--bradipo-scale", Math.min(across, down));
    banner.toggleAttribute("data-stretched", across > down);
  }

  /** Remembers `frame` as fractions of the room around the banner and as scales of its size, for a window of any size. */
  function saveFrame(frame) {
    const shown = bannerFrame(), room = bannerRoom();
    // Less than a point of room is no more than rounding errors, which would make any fraction of it.
    const fraction = (at, free, kept) => (free >= 1 ? clamp(at / free, 0, 1) : kept);
    const isDefault = Object.entries(bannerFrame(null)).every(([name, value]) => Math.abs(value - frame[name]) < 1e-6);
    placement = isDefault ? null : {
      x: fraction(frame.x, room.width - frame.width, placement?.x ?? 0.5),
      y: fraction(frame.y, room.height - frame.height, placement?.y ?? 1),
      // One that a small window keeps from its full size gets it back in a larger one, unless it's resized.
      width: frame.width === shown.width ? placement?.width ?? 1 : frame.width / bannerWidth,
      height: frame.height === shown.height ? placement?.height ?? 1 : frame.height / BANNER_HEIGHT,
    };
    placeBanner();
  }

  /** Which sides a drag from a point of the banner takes along, across and down: -1 for the left or the top one, 1 for
   * the right or the bottom one, 0 for neither. A corner takes two, and a drag from anywhere else moves the banner. */
  function sidesAt({ clientX, clientY, pointerType }) {
    const { x, y, width, height } = bannerFrame();
    const isTouch = pointerType === "touch";
    const side = (at, length, reach) => (at <= reach ? -1 : at >= length - reach ? 1 : 0);
    const sides = (reach) => [side(clientX - x, width, reach), side(clientY - y, height, reach)];
    const corner = sides(Math.min(isTouch ? 28 : 20, width / 3, height / 3));
    return corner[0] && corner[1] ? corner : sides(isTouch ? 12 : 8);
  }

  /** The new start and length of one axis, whose `side` moves by `delta` while the other stays put. */
  function resized(start, length, side, delta, natural, room) {
    const most = side < 0 ? start + length : room - start;
    const now = side ? Math.min(most, Math.max(natural * 0.75, length + side * delta)) : length;
    return [side < 0 ? start + length - now : start, now];
  }

  /** From an edge or a corner, a drag resizes the banner, and from anywhere else it moves it, also from a button, which
   * is only pressed without one. Returns a function that ends a drag where the banner is, for one that goes away. */
  function canBeDragged() {
    let end = null;
    banner.addEventListener("pointermove", (event) => {
      if (event.buttons || event.pointerType !== "mouse") return;
      const [x, y] = sidesAt(event);
      banner.style.cursor = x && y ? (x === y ? "nwse-resize" : "nesw-resize") : x ? "ew-resize" : y ? "ns-resize" : "";
    });

    banner.addEventListener("pointerdown", (press) => {
      if (press.button !== 0 || !press.isPrimary || press.target.closest(".bradipo-list")) return;
      const before = placement, start = bannerFrame(), [sideX, sideY] = sidesAt(press);
      let isDragging = false;

      const move = (event) => {
        if (event.pointerId !== press.pointerId) return;
        const dx = event.clientX - press.clientX, dy = event.clientY - press.clientY;
        if (!isDragging) {
          if (Math.hypot(dx, dy) < 4) return;
          isDragging = true;
          bannerControls.closeList();
          banner.setPointerCapture(press.pointerId);
          banner.setAttribute("data-dragged", "");
        }
        const room = bannerRoom();
        const [x, width] = resized(start.x, start.width, sideX, dx, bannerWidth, room.width);
        const [y, height] = resized(start.y, start.height, sideY, dy, BANNER_HEIGHT, room.height);
        saveFrame(sideX || sideY ? { x, y, width, height } : {
          ...start, x: clamp(start.x + dx, 0, room.width - width), y: clamp(start.y + dy, 0, room.height - height),
        });
      };
      end = () => {
        end = null;
        for (const [type, handler] of Object.entries(handlers)) removeEventListener(type, handler, true);
        banner.removeAttribute("data-dragged");
        if (!isDragging) return;
        save();
        refreshSettings();
      };
      const cancel = () => {
        placement = before;
        placeBanner();
        end();
      };
      const handlers = {
        pointermove: move,
        pointerup({ pointerId }) {
          if (pointerId !== press.pointerId) return;
          end();
          if (!isDragging) return;
          // The button that the drag began on isn't clicked.
          const ignore = (event) => { event.preventDefault(); event.stopPropagation(); };
          addEventListener("click", ignore, true);
          setTimeout(() => removeEventListener("click", ignore, true));
        },
        pointercancel({ pointerId }) { if (pointerId === press.pointerId) cancel(); },
        keydown(event) {
          if (event.key !== "Escape" || !isDragging) return;
          event.preventDefault();
          event.stopPropagation();
          cancel();
        },
      };
      for (const [type, handler] of Object.entries(handlers)) addEventListener(type, handler, true);
    });
    addEventListener("resize", () => {
      // A phrase takes less room in a small window.
      measuredWords = null;
      if (!banner.hidden) placeBanner();
    });
    return () => end?.();
  }

  // MARK: Settings window: controls

  /* A setting is { title, detail, info, words, needs, link, control, below }. `control` is a function that returns the
     elements beside the title, and `below` one that returns those under it. Both are given the title, the `label` attributes
     for the element that takes it, `refresh`, which registers what to do as the settings change, `isEnabled`, and
     `setProblem`. */

  function switchFor(key) {
    return ({ label, refresh }) => {
      const input = el("input.bradipo-switch", { type: "checkbox", role: "switch", ...label, onchange: () => set({ [key]: input.checked }) });
      refresh(() => { input.checked = settings[key]; });
      return [input];
    };
  }

  /** The select of a pop-up button, whose parent draws the button's arrows. */
  function popup(label, onchange) {
    const select = el("select", { ...label, onchange: (event) => onchange(event.target.value) });
    el("span.bradipo-popup", {}, select, el("span", {}, icon("settings-chevron.up.chevron.down")));
    return select;
  }

  /** Each option is [value, text], and a null is a line between two. */
  function setOptions(select, options, value) {
    const shown = JSON.stringify(options);
    if (select.dataset.options !== shown) {
      select.dataset.options = shown;
      select.replaceChildren(...options.map((option) => (option ? el("option", { value: option[0] }, option[1]) : el("hr"))));
    }
    select.value = value;
  }

  /** The arrows beside a field, for the pointer. With the keyboard, the field has its own. */
  function stepper(step) {
    return el("span.bradipo-stepper", { "aria-hidden": "true" }, button("button", { tabIndex: -1, onclick: () => step(1) },
      icon("settings-chevron.up")), button("button", { tabIndex: -1, onclick: () => step(-1) }, icon("settings-chevron.down")));
  }

  /** Preset lengths, and fields for any other, which save once the focus leaves the picker, so that 1:00 never passes
   * through 0:00 on its way to 0:30. */
  function lengthPicker(key, presets, canBeOff = false) {
    return ({ title, label, refresh, setProblem }) => {
      const field = (unit, max) => el("input.bradipo-field", {
        type: "number", inputMode: "numeric", min: 0, max, placeholder: "0", "aria-label": `${title}, ${unit}`,
      });
      const minutes = field("minutes", 99), seconds = field("seconds", 59);
      const fields = el("span.bradipo-length", { hidden: true }, minutes, "min", seconds, "sec");
      const select = popup(label, (value) => {
        if (value !== "custom") return finish(Number(value));
        minutes.value = Math.floor(settings[key] / 60);
        seconds.value = settings[key] % 60;
        fields.hidden = false;
        minutes.focus();
        minutes.select();
      });

      // As in DurationDraft.swift, more than a field takes is the most it takes, and only whole numbers are a length.
      const number = ({ value, max, validity }) =>
        (validity.badInput || validity.stepMismatch ? NaN : clamp(Number(value), 0, max));
      const typed = () => number(minutes) * 60 + number(seconds);
      function finish(length) {
        fields.hidden = true;
        setProblem("");
        set({ [key]: length });
      }
      fields.addEventListener("keydown", (event) => {
        if (event.key !== "Enter" && event.key !== "Escape") return;
        // Esc is for the fields first, and for a search in the sidebar the next time.
        event.stopPropagation();
        if (event.key === "Enter" && !typed()) return setProblem("Enter a length from 0:01 to 99:59.");
        finish(event.key === "Enter" ? typed() : settings[key]);
        select.focus();
      });
      for (const part of [fields, select]) {
        part.addEventListener("focusout", ({ relatedTarget }) => {
          if (fields.hidden || fields.contains(relatedTarget) || relatedTarget === select) return;
          const length = typed() || settings[key];
          if (!root.matches(":active")) return finish(length);
          // A press takes the focus before its click. The row folds up after it, or it would move what's being clicked.
          set({ [key]: length });
          addEventListener("mouseup", () => setTimeout(() => {
            if (!fields.contains(document.activeElement)) finish(settings[key]);
          }), { once: true, capture: true });
        });
      }
      refresh(() => {
        const current = settings[key];
        const lengths = [...new Set([...presets, ...(current ? [current] : [])])].sort((a, b) => a - b);
        setOptions(select, [...(canBeOff ? [["0", "Off"], null] : []), ...lengths.map((s) => [String(s), lengthTitle(s)]),
          null, ["custom", "Custom"]], fields.hidden ? String(current) : "custom");
      });
      return [fields, select.parentNode];
    };
  }

  /** One cycle of work and breaks to scale, up to the long break, with a line under it that says what the block under the
   * pointer is. More short breaks than there's room for are drawn once, with how many there are. */
  function cycleStrip() {
    const row = el("div.bradipo-cycle"), line = el("small");
    let columns = [];

    /** Texts that are wider than their blocks take room from the others, so only what the widths come to says how wide a
     * second is. */
    const scale = () => row.style.setProperty("--second",
      `${Math.min(...columns.filter(({ length }) => length).map(({ node, length }) => node.lastChild.getBoundingClientRect().width / length))}px`);
    new ResizeObserver(scale).observe(row);

    refreshers.push(() => {
      const { work, short, long, longBreaks } = settings, count = longBreaks ? settings.shortsBeforeLong : 1, drawn = count > 5 ? 1 : count;
      const workPart = ["Work interval", work], breakPart = (kind) => [breakTitle(kind), settings[kind], true];
      const total = (work + short) * count + (longBreaks ? work + long : 0);
      const summary = (title) => `The cycle takes ${title(total)}, then repeats.`;
      const rest = () => { delete row.dataset.pointed; setText(line, summary(lengthTitle)); };

      columns = [...Array(drawn).fill([workPart, breakPart("short")]).flat(),
        ...(drawn < count ? [["Short breaks before a long break"]] : []), ...(longBreaks ? [workPart, breakPart("long")] : [])]
        .map(([title, length, isBreak]) => {
          const minutes = Math.floor(length / 60), seconds = length % 60;
          const node = el("div.bradipo-cycle-part", { onmouseleave: rest, onmouseenter: () => {
            row.dataset.pointed = "";
            setText(line, `${title} · ${length ? lengthTitle(length) : count}`);
          } }, length ? el("i") : null, el("span", {}, length ? `${minutes}${seconds ? `:${String(seconds).padStart(2, "0")}` : ""}` : `×${count}`));
          node.toggleAttribute("data-break", Boolean(isBreak));
          node.style.setProperty("--length", length ?? 0);
          return { node, length };
        });
      row.replaceChildren(...columns.map(({ node }) => node));
      rest();
      scale();
      strip.setAttribute("aria-label", [`Work interval · ${spokenLength(work)}`, `Short break · ${spokenLength(short)}`,
        ...(longBreaks ? [`Short breaks before a long break · ${count}`, `Long break · ${spokenLength(long)}`] : []), summary(spokenLength)].join(". "));
    });
    const strip = el("div.bradipo-cycle-strip", { role: "img" }, row, line);
    return strip;
  }

  const shortBreakCount = ({ label, refresh }) => {
    const save = (count) => set({ shortsBeforeLong: clamp(Math.floor(count) || 1, 1, 99) });
    const input = el("input.bradipo-field", { type: "number", min: 1, max: 99, ...label, onchange: () => save(Number(input.value)) });
    refresh(() => { input.value = settings.shortsBeforeLong; });
    return [input, stepper((by) => save(settings.shortsBeforeLong + by))];
  };

  const toMinutes = (time) => { const [hours, minutes] = time.split(":").map(Number); return hours * 60 + minutes; };
  const toTime = (minutes) => [Math.floor(minutes / 60), minutes % 60].map((n) => String(n).padStart(2, "0")).join(":");

  /** A row for each day, with its blocks of hours. */
  const workingWeek = ({ refresh }) => {
    // Weeks start on Sunday in some regions and on Monday in others.
    const locale = new Intl.Locale(navigator.language);
    const first = (locale.getWeekInfo?.() ?? locale.weekInfo)?.firstDay ?? 1;
    const days = [0, 1, 2, 3, 4, 5, 6].map((offset) => (first + offset) % 7);

    function change(day, how) {
      const hours = structuredClone(settings.hours);
      how(hours[day]);
      set({ hours });
    }
    /** What it says under each block of a day, or on a day without any. */
    function notes(day) {
      const overnight = Math.max(0, ...settings.hours[(day + 6) % 7].filter(([start, end]) => end <= start).map(([, end]) => end));
      if (!settings.hours[day].length) return [overnight ? `Until ${toTime(overnight)}` : "Day off"];
      return settings.hours[day].map(([start, end]) => (end > start ? "" : end === start ? "Lasts 24 hours." : "Ends the next day."));
    }
    let isTimeChange = false;
    function row(day) {
      const name = WEEKDAYS[day], blocks = settings.hours[day];
      const add = button("button.bradipo-icon-button", {
        "aria-label": `Add hours to ${name}`, title: "Add hours", "data-key": `${day}-add`,
        onclick: () => change(day, (blocks) => {
          const end = blocks.at(-1)?.[1];
          blocks.push(end === undefined ? [9 * 60, 17 * 60] : [(end + 60) % DAY, (end + 120) % DAY]);
        }),
      }, icon("settings-plus.circle"));
      const time = (index, part) => {
        const save = (minutes) => {
          isTimeChange = true;
          change(day, (blocks) => { blocks[index][part] = minutes; });
          isTimeChange = false;
        };
        const show = () => { input.value = toTime(settings.hours[day][index][part]); };
        const input = el("input", {
          type: "time", value: toTime(blocks[index][part]), "aria-label": `${name}, block ${index + 1}, ${part ? "end" : "start"}`,
          "data-key": `${day}-${index}-${part}`,
          onchange: () => { if (input.value) save(toMinutes(input.value)); },
          // One that's left incomplete changes nothing, so it shows the time that still applies.
          onblur: () => { if (!input.value) show(); },
        });
        return el("span.bradipo-time", {}, input, stepper((by) => {
          save((settings.hours[day][index][part] + by * 60 + DAY) % DAY);
          show();
        }));
      };
      const lines = blocks.map((_, index) => el("div.bradipo-hours", {}, time(index, 0), "to", time(index, 1),
        button("button.bradipo-icon-button", {
          "aria-label": `Remove ${name} block ${index + 1}`, title: "Remove these hours", "data-key": `${day}-${index}-remove`,
          disabled: settings.hours.flat().length === 1, onclick: () => change(day, (blocks) => blocks.splice(index, 1)),
        }, icon("settings-minus.circle")),
        index === blocks.length - 1 ? add : el("span.bradipo-icon-button"), el("small", {}, notes(day)[index])));
      return el("div.bradipo-row", {}, el("span.bradipo-title", {}, name.slice(0, 3), el("span.bradipo-rest", {}, name.slice(3))),
        el("div.bradipo-day", {}, ...(lines.length ? lines
          : [el("div.bradipo-hours", {}, el("span.bradipo-value", { "data-note": "" }, notes(day)[0]), add)])));
    }
    const week = el("div", {}, ...days.map(row));
    let shown = settings.hours;
    refresh(() => {
      if (same(shown, settings.hours)) return;
      shown = settings.hours;
      if (isTimeChange) {
        // The fields stay, as someone is typing in one or on the way to the next, and even `focus()` would make Chrome
        // forget a digit. The focus doesn't tell: Chrome has it nowhere while a digit completes the hours.
        const texts = days.flatMap(notes);
        week.querySelectorAll("small, [data-note]").forEach((note, index) => setText(note, texts[index]));
        return;
      }
      const focused = week.contains(document.activeElement) ? document.activeElement.dataset.key : null;
      week.replaceChildren(...days.map(row));
      if (!focused) return;
      // A removed block takes its button along, so the focus goes to the one that adds hours to that day.
      const find = (name) => week.querySelector(`[data-key="${name}"]`);
      (find(focused) ?? find(`${focused.split("-")[0]}-add`)).focus({ preventScroll: true });
    });
    return [week];
  };

  const previewButton = ({ refresh }) => {
    const node = button("button.bradipo-button", { onclick: togglePreview });
    refresh(() => {
      node.textContent = preview ? "End Preview" : "Preview";
      node.disabled = Boolean(timer.current);
    });
    return [node];
  };

  const bannerReset = ({ refresh }) => {
    const node = button("button.bradipo-button", { onclick: () => { placement = null; save(); render(); refreshSettings(); } },
      "Reset on All Displays");
    refresh(() => { node.disabled = !placement; });
    return [node];
  };

  const restoreButton = (key, onRestore) => ({ title, refresh }) => {
    const node = button("button.bradipo-button", {
      "aria-label": `${title}, restore the default`, onclick: () => { onRestore?.(); set({ [key]: DEFAULTS[key] }); },
    }, "Restore Default");
    refresh(() => { node.disabled = same(settings[key], DEFAULTS[key]); });
    return [node];
  };

  const phrasesEditor = (key, kind) => ({ label, refresh }) => {
    const area = el("textarea.bradipo-phrases", {
      rows: 4, ...label, placeholder: breakTitle(kind), oninput: () => set({ [key]: area.value }),
    });
    refresh(() => { if (area.value !== settings[key]) area.value = settings[key]; });
    return [area];
  };

  const accentPicker = (context) => {
    const input = el("input.bradipo-color", {
      type: "color", ...context.label, oninput: () => { previewGlow(); set({ accent: input.value }); },
    });
    context.refresh(() => { input.value = settings.accent; });
    return [...restoreButton("accent", previewGlow)(context), input];
  };

  const glowSlider = ({ label, refresh }) => {
    const percent = el("output.bradipo-percent");
    const input = el("input.bradipo-slider", {
      type: "range", max: 100, ...label, oninput: () => { previewGlow(); set({ glow: input.value / 100 }); },
      onpointerdown: ({ button }) => { isGlowSliderHeld = button === 0; if (isGlowSliderHeld) clearTimeout(glowPreviewEnd); },
    });
    refresh(() => {
      input.value = Math.round(settings.glow * 100);
      percent.textContent = `${input.value}%`;
      input.setAttribute("aria-valuetext", percent.textContent);
      input.style.setProperty("--value", input.value / 100);
    });
    return [input, percent];
  };

  function soundPicker(key) {
    return ({ title, label, refresh }) => {
      const nameKey = `${key}Name`;
      const select = popup({ "aria-label": `${title}, sound` }, (name) => { set({ [nameKey]: name }); play(name); });
      setOptions(select, Object.keys(SOUNDS).map((name) => [name, name]), settings[nameKey]);
      const input = switchFor(key)({ label, refresh });
      refresh(() => { select.value = settings[nameKey]; select.disabled = !settings[key]; });
      return [select.parentNode, ...input];
    };
  }

  function scriptPicker(key) {
    return ({ title, refresh }) => {
      const input = el("input", { type: "file", hidden: true, onchange: () => { if (input.files[0]) set({ [key]: input.files[0].name }); } });
      const name = el("span.bradipo-value.bradipo-file");
      const remove = button("button.bradipo-icon-button", {
        "aria-label": `${title}, remove the file`, title: "Remove the file", onclick: () => { input.value = ""; set({ [key]: "" }); },
      }, icon("settings-minus.circle"));
      refresh(() => { name.textContent = name.title = settings[key]; name.hidden = remove.hidden = !settings[key]; });
      return [name, button("button.bradipo-button", { "aria-label": `${title}, choose a file`, onclick: () => input.click() }, "Choose…"),
        remove, input];
    };
  }

  function shortcutPicker(key) {
    return ({ title, refresh }) => {
      const select = popup({ "aria-label": `${title}, shortcut` }, (value) => set({ [key]: value }));
      setOptions(select, [["", "None"], null, ["Pause Music", "Pause Music"], ["Set Focus", "Set Focus"]], settings[key]);
      refresh(() => { select.value = settings[key]; });
      return [select.parentNode];
    };
  }

  const addApp = (key) => ({ title }) => [button("button.bradipo-button", {
    "aria-label": `Add App to ${title}`,
    onclick: async () => {
      const name = (await ask({ title, field: el("input.bradipo-field", { placeholder: "App name", maxLength: 40 }), confirm: "Add" }))?.trim();
      if (name) set({ [key]: [...new Set([...settings[key], name])] });
    },
  }, "Add App…")];

  /** A row for each app that's open or chosen, with a switch, and the chosen ones first or last. Each keeps its place as
   * someone clicks, until the section is opened again, or an app opens or is added. */
  const appRows = (key, open, { chosenLast = false, detail = null, empty = null } = {}) => ({ refresh, isEnabled }) => {
    const list = el("div");
    let opened, names = [];
    refresh(() => {
      // Greyed out, the list doesn't say which apps are open, or that none are.
      const nowOpen = isEnabled() ? open() : null, chosen = settings[key];
      if (!same(opened, nowOpen) || !chosen.every((name) => names.includes(name))) {
        opened = nowOpen;
        const others = (opened ?? []).filter((name) => !chosen.includes(name));
        names = (chosenLast ? [others, chosen] : [chosen, others]).flatMap((apps) => apps.toSorted((a, b) => a.localeCompare(b)));
        list.replaceChildren(...names.map((name) => {
          const input = el("input.bradipo-switch", {
            type: "checkbox", role: "switch", value: name,
            onchange: () => set({ [key]: input.checked ? [...settings[key], name] : settings[key].filter((app) => app !== name) }),
          });
          return el("label.bradipo-row.bradipo-app", {}, el("span.bradipo-app-icon", { "aria-hidden": "true" }, name[0]),
            el("span.bradipo-title", {}, name, detail && others.includes(name) && el("small", {}, detail)), input);
        }));
        if (opened && !names.length && empty) list.append(el("div.bradipo-row.bradipo-value", {}, empty));
      }
      for (const input of list.querySelectorAll("input")) input.checked = settings[key].includes(input.value);
    });
    return [list];
  };

  const noBreaks = ({ refresh }) => {
    const none = el("span.bradipo-value", {}, "No breaks");
    refresh(() => { none.hidden = Boolean(pastBreaks.length); });
    return [none];
  };

  /** A table, and a list of the days for where it doesn't fit. */
  const recentDays = ({ refresh }) => {
    const table = el("table.bradipo-days"), list = el("div.bradipo-day-list");
    refresh(() => {
      const days = Array.from({ length: HISTORY_DAYS }, (_, index) => HISTORY_DAYS - 1 - index);
      const count = (how, daysAgo) =>
        pastBreaks.filter(({ at, how: ended }) => ended === how && at >= dayStart(daysAgo) && at < dayStart(daysAgo - 1)).length;
      const rows = Object.entries(OUTCOMES).map(([how, name]) => ({ name, counts: days.map((day) => count(how, day)) }))
        .filter(({ counts }) => counts.some(Boolean));
      const weekday = (daysAgo) => WEEKDAYS[new Date(dayStart(daysAgo)).getDay()];
      table.hidden = list.hidden = !rows.length;
      table.replaceChildren(
        el("thead", {}, el("tr", {}, el("td"), ...days.map((day) => el("th", { scope: "col" }, day ? weekday(day).slice(0, 3) : "Today")))),
        el("tbody", {}, ...rows.map(({ name, counts }) => el("tr", {}, el("th", { scope: "row" }, name),
          ...counts.map((count) => el("td", { "data-zero": count ? null : "" }, String(count)))))));
      const outcomes = (index) => rows.map(({ name, counts }) => [counts[index], name]).filter(([count]) => count)
        .map(([count, name]) => `${count} ${(count === 1 ? name.replace("their", "its").replace("breaks", "break") : name).toLowerCase()}`).join("\n");
      list.replaceChildren(...days.map((day, index) => el("div.bradipo-row", {}, ["Today", "Yesterday"][day] ?? weekday(day),
        el("span.bradipo-value", {}, outcomes(index) || "No breaks"))).reverse());
    });
    return [table, list];
  };

  const clearHistory = ({ refresh }) => {
    const node = button("button.bradipo-button", {
      onclick: async () => {
        const text = "Every break in it will be deleted from this Mac.";
        if (!await ask({ title: "Clear all history?", text, confirm: "Clear History", destructive: true })) return;
        breakStart = null;
        setHistory([]);
      },
    }, "Clear History");
    refresh(() => { node.disabled = !pastBreaks.length; });
    return [node];
  };

  const MOMENTS = ["always", "nearBreaks", "duringBreaks", "never"];

  /** The countdown shows from one of three moments on, so choosing it in one row also selects it in those below. */
  function menuBarMoment(moment, sample) {
    return ({ title, refresh }) => {
      const name = newId();
      const choice = (isCountdown, label, face) => {
        const input = el("input", {
          type: "radio", name, "aria-label": label, onchange: () => {
            const from = MOMENTS.indexOf(settings.menuBar);
            const shows = from <= moment;
            if (isCountdown !== shows) set({ menuBar: MOMENTS[isCountdown ? moment : moment + 1] });
          },
        });
        refresh(() => { input.checked = isCountdown === (MOMENTS.indexOf(settings.menuBar) <= moment); });
        return el("label", {}, input, face);
      };
      return [el("span.bradipo-segments", { role: "radiogroup", "aria-label": title },
        choice(false, "Sloth", el("span.bradipo-sloth")), choice(true, "Countdown", el("span", { "aria-hidden": "true" }, sample)))];
    };
  }

  const text = (value) => () => [el("span.bradipo-value", {}, value)];

  const checkForUpdates = () => [button("button.bradipo-button", {
    onclick: () => ask({
      title: "This works in the app",
      text: "There, it looks for a newer version and installs it. [See the latest release](https://github.com/marcoieni/bradipo/releases/latest)",
      confirm: "OK", cancel: null,
    }),
  }, "Check for Updates…")];

  const restoreAll = ({ refresh }) => {
    const node = button("button.bradipo-button", {
      onclick: async () => {
        const changed = Object.keys(changedSettings());
        const looks = ["banner", "accent", "glow", "screenSharing", "startSound", "endSound", "startSoundName", "endSoundName",
          "menuBar", "deferMeetings", "cameraHolds", "deferFullScreen", "holdingApps", "ignoredApps", "keepHistory", "launchAtLogin"];
        const lines = [
          changed.some((key) => !looks.includes(key))
            && "Your custom schedules, break phrases, and automation choices will be cleared.",
          !settings.keepHistory && "The history will be turned on again.",
          settings.launchAtLogin && "Launch at login will be turned off.",
        ].filter(Boolean);
        const title = "Restore all settings to their defaults?";
        if (await ask({ title, text: lines.join(" "), confirm: "Restore Defaults", destructive: true })) {
          placement = null;
          set(DEFAULTS);
        }
      },
    }, "Restore Defaults");
    refresh(() => { node.disabled = !placement && !Object.keys(changedSettings()).length; });
    return [node];
  };

  // MARK: Settings window: sections

  const minutes = (...counts) => counts.map((count) => count * 60);
  const delayDetail = (key, detail, note) => () =>
    (settings[key] > settings.work ? `${detail} The work interval is shorter, so ${note} at most ${lengthTitle(settings.work)}.` : detail);
  const SCRIPT_INFO = "The file must be executable, and a script must start with a line that names its interpreter, such as `#!/bin/sh`. "
    + "It gets two environment variables: `BRADIPO_EVENT` is `break-start` or `break-end`, and `BRADIPO_BREAK` is `short` or `long`.";
  const SHORTCUT_INFO = "The shortcut gets a dictionary as its input: `event` is `break-start` or `break-end`, and `break` is `short` or `long`.";
  const AT_START = "Also when you start the break yourself.";
  const AT_END = "Also when you stop or snooze the break, or time away ends it.";
  const SCRIPT_WORDS = "Choose…, Choose, Shell, Command, Program, Executable, Hook";
  const SHORTCUT_WORDS = "Shortcuts, Siri Shortcuts, Automator";
  const PHRASE_WORDS = "Banner text, Message, Suggestions, Ideas, Exercises, Restore Default";
  const MOMENT_WORDS = "Sloth, Countdown, Icon, Hide";

  /** As in SettingsCatalog.swift: each section's boxes, and the settings in each, with other words that a search finds
   * them by. `top` is a box above them that isn't a setting. `note` says what works only in the app, on a page's own ground
   * rather than in the window. */
  const SECTIONS = {
    rhythm: { title: "Rhythm", icon: "sidebar-timer", tint: "green", top: cycleStrip, boxes: [
      [{ title: "Work interval", control: lengthPicker("work", minutes(5, 10, 20, 30, 45, 60)),
        words: "Custom, Break interval, Break frequency, Time between breaks, How often" },
      { title: "Short break length", control: lengthPicker("short", [20, 30, 60, 120, 300]), words: "Custom, Break time, Break duration" }],
      [{ title: "Long breaks", control: switchFor("longBreaks"), detail: "Turn off to take only short breaks." },
        { title: "Long break length", control: lengthPicker("long", minutes(5, 10, 15, 20, 30)), needs: ["longBreaks"],
          words: "Custom, Break time, Break duration",
          info: "If the long break is next and you're away from the Mac for at least this long, the time away counts as the long break and a new cycle starts. You're away while the screen is locked, the screen saver is on, the Mac or its display is asleep, or the Mac is switched to another user." },
        { title: "Short breaks before a long break", control: shortBreakCount, needs: ["longBreaks"],
          words: "Long break after, Long break frequency" }],
      [{ title: "Snooze length", control: lengthPicker("snooze", [20, 60, 120, 300, 600]), words: "Postpone, Delay, Later, Custom",
        detail: delayDetail("snooze", "A snoozed break doesn't count toward the long break. A break of the same kind comes back after this long.", "a snooze lasts") }],
    ] },
    "working-hours": { title: "Working Hours", icon: "sidebar-briefcase.fill", tint: "orange", boxes: [
      [{ title: "Remind only during working hours", control: switchFor("hoursOnly"), words: "Schedule",
        detail: "Outside them, no break comes due, and the countdown waits at its full length." }],
      [{ title: "Days and hours", below: workingWeek, needs: ["hoursOnly"],
        words: `Schedule, Blocks, Start, End, Time, Weekdays, Weekends, Day off, ${WEEKDAYS}` }],
    ] },
    "break-screen": { title: "Break Screen", icon: "sidebar-inset.filled.bottomthird.rectangle", tint: "purple",
      note: "Only the app can keep breaks out of screen sharing.", boxes: [
        [{ title: "Preview a break", control: previewButton, words: "Preview, End Preview, Test, Try, Demo",
          detail: "Shows the border glow and the banner as a short break would. It doesn't count as a break." }],
        [{ title: "Show the break banner", control: switchFor("banner"),
          detail: () => (settings.glow ? "Without it, a break shows only the border glow."
            : "The border glow is at 0%, so without the banner a break shows nothing.") },
        { title: "Banner size and position", control: bannerReset, words: "Reset on All Displays",
          detail: "Drag the banner during a break or a preview to move or resize it." }],
        [{ title: "Short break phrases", control: restoreButton("shortPhrases"), below: phrasesEditor("shortPhrases", "short"),
          needs: ["banner"], words: PHRASE_WORDS, detail: "One per line. Each short break shows one of them at random in the banner." },
        { title: "Long break phrases", control: restoreButton("longPhrases"), below: phrasesEditor("longPhrases", "long"),
          needs: ["banner", "longBreaks"], words: PHRASE_WORDS,
          detail: "One per line. Each long break shows one of them at random in the banner.",
          link: () => settings.banner && !settings.longBreaks && ["Turn on Long breaks in Rhythm to edit them.", "Long breaks"] }],
        [{ title: "Accent color", control: accentPicker, words: "Restore Default, Default color",
          detail: "Colors the border glow and the banner." },
        { title: "Border glow intensity", control: glowSlider,
          detail: "Adjust the intensity to preview the glow on every display. At 0% the border disappears." }],
        [{ title: "Show breaks in screen sharing", control: switchFor("screenSharing"),
          words: "Screenshot, Screenshots, Recording, Recordings, Capture",
          detail: "Also in recordings and screenshots. Some capture apps might show breaks anyway." }],
      ] },
    sounds: { title: "Sounds", icon: "sidebar-speaker.wave.2.fill", tint: "pink",
      note: "The demo imitates macOS sounds.", boxes: [
        [{ title: "Play a sound when a break starts", control: soundPicker("startSound"), detail: "Not when you start the break yourself.",
          words: "Play Sound When Breaks Start" },
          { title: "Play a sound when a break ends", control: soundPicker("endSound"), detail: "Only after a break that runs its full length.",
            words: "Play Sound When Breaks End" }],
      ] },
    automation: { title: "Automation", icon: "sidebar-bolt.fill", tint: "indigo",
      note: "Only the app runs scripts and shortcuts.", boxes: [
        [{ title: "Run a script when a break starts", control: scriptPicker("startScript"), detail: AT_START, info: SCRIPT_INFO, words: SCRIPT_WORDS },
          { title: "Run a script when a break ends", control: scriptPicker("endScript"), detail: AT_END, info: SCRIPT_INFO, words: SCRIPT_WORDS }],
        [{ title: "Run a shortcut when a break starts", control: shortcutPicker("startShortcut"), detail: AT_START, info: SHORTCUT_INFO, words: SHORTCUT_WORDS },
          { title: "Run a shortcut when a break ends", control: shortcutPicker("endShortcut"), detail: AT_END, info: SHORTCUT_INFO, words: SHORTCUT_WORDS }],
      ] },
    meetings: { title: "Meetings", icon: "sidebar-video.fill", tint: "teal",
      note: "Try a simulated call in the demo.",
      pretend: { what: call, start: () => "Join a Call", stop: () => "Hang Up" }, boxes: [
        [{ title: "Defer breaks during meetings", control: switchFor("deferMeetings"), words: "Microphone, Camera",
          detail: "A break that comes due waits while another app uses the microphone." },
        { title: "Camera holds breaks", control: switchFor("cameraHolds"), needs: ["deferMeetings"],
          words: "Desk View, Virtual camera, Webcam, Microphone only",
          detail: "Turn off if a virtual camera or Desk View keeps the camera on all day." },
        { title: "Grace period after a meeting", control: lengthPicker("meetingGrace", [5, 10, 20, 30, 60], true), needs: ["deferMeetings"],
          words: "Delay, Wait, Custom",
          detail: delayDetail("meetingGrace", "Once a meeting stops holding a break, the break waits before it starts.", "the grace period lasts"),
          info: "If a meeting holds the break again during the grace period, the grace period starts over when the meeting ends. If an app in front is the last to hold the break, the grace period after an app applies instead." }],
        [{ title: "Ignored apps", needs: ["deferMeetings"], control: addApp("ignoredApps"), words: "Microphone, Add App…",
          below: appRows("ignoredApps", () => (pretending?.kind === "meeting" ? [pretending.name] : []),
            { chosenLast: true, detail: "Using the microphone", empty: "No apps are using the microphone" }),
          detail: "An ignored app can use the microphone without holding breaks. Ignoring doesn't cover the camera.",
          info: "Some apps record through a shared macOS service, as Safari does through `com.apple.WebKit.GPU`. To ignore one, turn on that service here while the app uses the microphone. That ignores every app that records through the service." }],
      ] },
    apps: { title: "Apps", icon: "sidebar-square.grid.2x2.fill", tint: "blue",
      note: "The demo simulates opening an app.",
      pretend: { what: frontApp, start: ({ name, isFullScreen }) => `Open ${name}${isFullScreen ? " in Full Screen" : ""}`, stop: ({ name }) => `Close ${name}` }, boxes: [
        [{ title: "Defer breaks in full screen", control: switchFor("deferFullScreen"), words: "Fullscreen",
          detail: "A break that comes due waits while the app in front fills a screen." },
        { title: "Grace period after an app", control: lengthPicker("appGrace", [5, 10, 20, 30, 60], true), words: "Delay, Wait, Custom",
          detail: delayDetail("appGrace", "Once an app in front stops holding a break, the break waits before it starts.", "the grace period lasts"),
          info: "If an app in front holds the break again during the grace period, the grace period starts over once the app stops holding it. If a meeting is the last to hold the break, such as a call that's still on by then, the grace period after a meeting applies instead." }],
        [{ title: "Apps that hold breaks", control: addApp("holdingApps"), words: "Games, In front, Add App…",
          below: appRows("holdingApps", () => [DEFAULT_FRONT_APP, "Keynote", "QuickTime Player"]),
          detail: "A break that comes due waits while one of them is in front.",
          info: "Only an app with an icon in the Dock can be in front. An app without one, such as a menu bar app or the Raycast launcher, never holds breaks, even if you add it here." }],
      ] },
    history: { title: "History", icon: "sidebar-chart.bar.fill", tint: "brown", boxes: [
      [{ title: "Keep a history of breaks", control: switchFor("keepHistory"), detail: "Kept only on this Mac." }],
      [{ title: "The last 7 days", control: noBreaks, below: recentDays, words: "Statistics, Stats, Log",
        info: "bradipo can't tell whether you rested, so the history says only how each break ended: it ran its full length, you stopped or snoozed it, or time away, such as locking the screen, ended it. A snoozed break comes back as a break of its own. When the long break is next, time away can count as it." }],
      [{ title: "Clear all history", control: clearHistory, words: "Clear History" }],
    ] },
    general: { title: "General", icon: "sidebar-gearshape.fill", tint: "gray",
      note: "Only the app launches at login and updates itself.", boxes: [
        [{ title: "Launch at login", control: switchFor("launchAtLogin") }],
        [{ title: "Menu bar while working", control: menuBarMoment(0, "19:42"), words: MOMENT_WORDS,
          detail: "Selecting the countdown in one row also selects it in the rows below." },
        { title: "Menu bar in the minute before a break", control: menuBarMoment(1, "00:59"), words: MOMENT_WORDS },
        { title: "Menu bar during a break", control: menuBarMoment(2, "1:45"), words: MOMENT_WORDS }],
        [{ title: "Version", control: text(VERSION), words: "About bradipo" },
          { title: "Updates", control: checkForUpdates, detail: "bradipo never checks on its own.", words: "Check for Updates…" },
          { title: "Source code", control: () => [el("a", { href: "https://github.com/marcoieni/bradipo" }, "github.com/marcoieni/bradipo")],
            words: "About bradipo, GitHub, Commit" }],
        [{ title: "Reset all settings", control: restoreAll, words: "Restore Defaults" }],
      ] },
  };

  /** Every place that a search can find and the window can show: { section, setting }, without a setting for a section. */
  const PLACES = [...Object.keys(SECTIONS).map((section) => ({ section, setting: null })),
    ...Object.entries(SECTIONS).flatMap(([section, { boxes }]) => boxes.flat().map((setting) => ({ section, setting })))];
  const placeOf = (section, title = null) =>
    PLACES.find((place) => (title ? place.setting?.title === title : place.section === section));

  // MARK: Settings window: notes

  const notes = [];

  /** What each section can't do here, all in one place, so that its room stays the same as they change. */
  function mountNotes(parent) {
    parent.classList.add("bradipo-notes");
    for (const [id, { note, pretend: { what, start, stop } = {} }] of Object.entries(SECTIONS)) {
      if (!note) continue;
      const isOn = () => pretending?.kind === what().kind;
      const toggle = what && button("button", { onclick: () => pretend(isOn() ? null : what()) });
      const status = what && el("small.bradipo-note-status");
      const node = el("p.bradipo-note", { id: `bradipo-note-${id}` }, `${note} `, toggle ?? null, status ?? null);
      parent.append(node);
      notes.push({ id, node, update() {
        node.toggleAttribute("data-shown", section === id);
        if (!what) return;
        setText(toggle, isOn() ? stop(pretending) : start(what()));
        toggle.title = toggle.textContent;
        setText(status, pretending ? `${statusLine()}${timer.heldBy ? "" : ` · ${clockTime(timer)}`}` : "");
      } });
    }
  }

  const renderNotes = () => { for (const { update } of notes) update(); };

  // MARK: Settings window: search

  const isLetter = (character) => /\p{L}/u.test(character ?? "");
  const folded = (text) => text.normalize("NFD").replace(/\p{M}/gu, "").replaceAll("’", "'").replaceAll("…", "...").toLowerCase();

  /** The places that `query` finds, best first, each with the parts of its title that match, as SettingsSearch.swift
   * ranks them: a whole title, then titles in which every word starts one, then a whole keyword, then the rest. */
  function find(query, places = PLACES) {
    const words = folded(query).split(/\s+/).filter(Boolean);
    /** Where a word is in a text, and whether it starts a word there, which it does if it can. */
    function match(text, word) {
      let at = text.indexOf(word);
      const first = at;
      while (at > 0 && isLetter(text[at - 1])) at = text.indexOf(word, at + 1);
      return { at: at < 0 ? first : at, isStart: at >= 0, length: word.length };
    }
    const hits = [];
    for (const { section, setting } of words.length ? places : []) {
      const title = folded((setting ?? SECTIONS[section]).title), keywords = folded(setting?.words ?? "").split(/, ?/);
      const found = words.map((word) => match(title, word));
      if (!found.every(({ at }, index) => at >= 0 || keywords.some((keyword) => keyword.includes(words[index])))) continue;
      const whole = words.join(" ");
      const rank = title === whole ? 3 : found.every(({ isStart }) => isStart) ? 2 : keywords.includes(whole) ? 1 : 0;
      if (setting || rank >= 2) hits.push({ section, setting, rank, matches: found.filter(({ at }) => at >= 0) });
    }
    if (!hits.length && places === PLACES) {
      // A section's name can narrow the search: "sounds ends" is the end's sound.
      for (const { section } of PLACES.filter(({ setting }) => !setting)) {
        const others = words.filter((word) => !match(folded(SECTIONS[section].title), word).isStart);
        if (others.length < words.length) {
          hits.push(...find(others.join(" "), PLACES.filter((place) => place.setting && place.section === section)));
        }
      }
    }
    return hits.sort((a, b) => b.rank - a.rank);
  }

  /** `title` with its matches marked. */
  function marked(title, matches) {
    const parts = [];
    let from = 0;
    for (const { at, length } of matches.toSorted((a, b) => a.at - b.at)) {
      if (at < from) continue;
      parts.push(title.slice(from, at), el("mark", {}, title.slice(at, at + length)));
      from = at + length;
    }
    return [...parts, title.slice(from)];
  }

  // MARK: Settings window

  let pane = null;
  let section = Object.keys(SECTIONS)[0];
  /** The section to go back to once a search is over. */
  let home = section;
  /** What a search has selected, or null without one. */
  let chosen = null;
  let refreshers = [];

  function refreshSettings() {
    for (const refresh of refreshers) refresh();
    renderNotes();
  }

  function mountSettings(parent) {
    const list = el("div.bradipo-tabs", {
      id: newId(), role: "tablist", "aria-label": "Settings", "aria-orientation": "vertical",
      onkeydown: (event) => {
        const sideways = event.key.match(/^Arrow(Left|Right)$/);
        if (moveFocus(event, pane.tabs, sideways ? "ArrowLeft" : "ArrowUp", sideways ? "ArrowRight" : "ArrowDown")) {
          choose(document.activeElement.place);
        }
      },
    });
    const field = el("input", { type: "search", placeholder: "Search", "aria-label": "Search settings", "aria-controls": list.id,
      autocomplete: "off", spellcheck: false, oninput: () => search(field.value), onkeydown: (event) => {
        const step = { ArrowUp: -1, ArrowDown: 1 }[event.key];
        if (!step && event.key !== "Enter") return;
        event.preventDefault();
        const at = pane.tabs.findIndex((tab) => tab.getAttribute("aria-selected") === "true");
        const tab = pane.tabs[clamp(at + (step ?? 0), 0, pane.tabs.length - 1)];
        if (!tab) return;
        choose(tab.place, !step);
        say((tab.place.setting ?? SECTIONS[tab.place.section]).title);
      } });
    const clear = button("button.bradipo-icon-button", { "aria-label": "Clear the search", hidden: true, onclick: () => { search(""); field.focus(); } },
      icon("settings-xmark.circle.fill"));
    const panel = el("div.bradipo-panel", { id: newId(), role: "tabpanel", tabIndex: -1 });
    const node = el("div.bradipo-settings", {
      role: "group", "aria-label": "bradipo settings", onkeydown: (event) => {
        // An open popover takes Esc for itself.
        if (event.key !== "Escape" || !field.value || panel.querySelector(":popover-open")) return;
        event.preventDefault();
        search("");
        if (!node.contains(document.activeElement)) field.focus();
      },
    }, el("div.bradipo-window", {}, el("div.bradipo-sidebar", {},
      el("div.bradipo-lights", { "aria-hidden": "true" }, el("i"), el("i"), el("i")),
      el("div.bradipo-search", {}, icon("settings-magnifyingglass"), field, clear), list), panel));
    pane = { node, list, field, clear, panel, tabs: [], rows: new Map() };
    // What the page had there is for a browser without JavaScript.
    parent.replaceChildren(node);
    section = null;
    search("");
  }

  /** Fills the sidebar with what `query` finds, and shows the best of it, or with the sections without one. */
  function search(query) {
    const hits = query.trim() ? find(query) : null;
    pane.field.value = query;
    pane.clear.hidden = !query;
    const rows = (hits ?? PLACES.filter(({ setting }) => !setting)).map(({ section, setting, matches = [] }) => {
      const { title, icon: name, tint } = SECTIONS[section];
      const place = placeOf(section, setting?.title);
      return Object.assign(button("button.bradipo-tab", {
        id: setting ? newId() : `bradipo-tab-${section}`, role: "tab", "data-section": section, "data-setting": setting ? "" : null,
        "aria-controls": pane.panel.id, title: setting ? "" : title, onclick: () => choose(place, Boolean(chosen), true),
      }, el("span.bradipo-tile", { "data-tint": tint }, icon(name)),
      el("span.bradipo-tab-title", {}, ...marked((setting ?? SECTIONS[section]).title, matches))), { place });
    });
    const [sections, results] = [false, true].map((isSetting) => rows.filter((row) => row.hasAttribute("data-setting") === isSetting));
    pane.tabs = [...sections, ...results];
    pane.list.toggleAttribute("data-results", Boolean(hits));
    pane.list.replaceChildren(...sections, ...(results.length ? [el("div.bradipo-results-title", {}, "Settings"), ...results] : []),
      ...(rows.length ? [] : [el("div.bradipo-no-results", {}, icon("settings-magnifyingglass"), el("strong", {}, `No Results for “${query.trim()}”`),
        "Check the spelling or try a new search.")]));
    if (hits && !hits.length) return say("No results");
    chosen = hits && rows[0].place;
    if (chosen) tour.stay();
    show(chosen ?? placeOf(home));
  }

  /** From the sidebar. Without a search, it also takes the page to the block that explains the section. */
  function choose(place, takesFocus = false, isClick = false) {
    home = place.section;
    if (chosen) chosen = place;
    show(place);
    if (!chosen) tour.scrollTo(home);
    if (!takesFocus || !place.setting) return;
    const control = mainControl(pane.rows.get(place.setting)), row = control?.closest(".bradipo-row");
    if (row) reveal(row, pane.panel, titleHeight());
    // The field that a finger's tap would focus brings up a keyboard over the setting.
    if (!control || (isClick && matchMedia("(pointer: coarse)").matches)) return;
    control.focus({ preventScroll: true });
    if (row) return;
    // The phrases can be taller than the panel, so what shows is their end, with the caret.
    control.selectionStart = control.value.length;
    control.scrollTop = control.scrollHeight;
    pane.panel.scrollTop += Math.max(0, control.getBoundingClientRect().bottom + 8 - pane.panel.getBoundingClientRect().bottom);
  }

  /** What takes the focus for a setting: of the working hours, the day that the search names, or else the first with hours,
   * and of the others, the control that the title is for, or else the first one. */
  function mainControl(node) {
    const words = folded(pane.field.value).split(/\s+/).filter(Boolean);
    const [day, other] = WEEKDAYS.filter((name) => words.some((word) => name.toLowerCase().startsWith(word)));
    return (day && !other && usable(node, `[data-key^="${WEEKDAYS.indexOf(day)}-"]`)[0])
      || usable(node, "fieldset :is([aria-labelledby], [type='time'])")[0]
      || usable(node, "fieldset :is(button, input, select, textarea, a)")[0];
  }

  /** Shows a section, also from its block on the page, which ends a search. */
  function showSection(id) {
    home = id;
    if (pane.field.value) search("");
    else show(placeOf(id));
  }

  let unmark;
  /** Of the panel, which its rows scroll under. */
  const titleHeight = () => pane.panel.firstElementChild.offsetHeight;

  /** Shows a section, or a setting in it, marked for a moment. */
  function show(place) {
    const selected = pane.tabs.find((tab) => tab.place === place) ?? pane.tabs[0];
    for (const tab of pane.tabs) {
      tab.setAttribute("aria-selected", String(tab === selected));
      tab.tabIndex = tab === selected ? 0 : -1;
    }
    reveal(selected, pane.list);
    if (section !== place.section) {
      section = place.section;
      renderSection();
      pane.panel.scrollTop = 0;
    }
    clearTimeout(unmark);
    pane.panel.querySelector("[data-marked]")?.removeAttribute("data-marked");
    const row = pane.rows.get(place.setting);
    if (row) {
      const box = row.parentNode.getBoundingClientRect(), view = pane.panel.getBoundingClientRect();
      pane.panel.scrollTop += box.top - view.top - titleHeight();
      reveal(row, pane.panel, titleHeight());
      row.setAttribute("data-marked", "");
      unmark = setTimeout(() => row.removeAttribute("data-marked"), 1500);
    }
  }

  /** Scrolls `parent`, whose top `covered` pixels are behind something, until `node` shows, or as much of it as fits.
   * `scrollIntoView` would scroll the page too. */
  function reveal(node, parent, covered = 0) {
    const { top, bottom } = node.getBoundingClientRect(), view = parent.getBoundingClientRect();
    parent.scrollTop += Math.min(top - view.top - covered, Math.max(0, bottom + 8 - view.bottom));
  }

  function renderSection() {
    const { title, top, boxes } = SECTIONS[section];
    refreshers = [];
    pane.rows.clear();
    pane.panel.setAttribute("aria-label", title);
    pane.panel.setAttribute("aria-describedby", `bradipo-note-${section}`);
    pane.panel.replaceChildren(el("div.bradipo-panel-title", { "aria-hidden": "true" }, title),
      ...(top ? [el("div.bradipo-box", {}, top())] : []), ...boxes.map((settings) => el("div.bradipo-box", {}, ...settings.map(renderSetting))));
    refreshSettings();
  }

  function renderSetting(setting) {
    const { title, control = () => [], below, detail = "", link, info, needs = [] } = setting;
    const titleId = newId(), detailId = newId();
    const detailNode = el("small", { id: detailId });
    let problem = "", shown;
    const showDetail = () => {
      const [words, target] = link?.() || [];
      const now = problem || words || (typeof detail === "function" ? detail() : detail);
      if (shown === now) return;
      shown = now;
      detailNode.hidden = !now;
      detailNode.replaceChildren(words
        ? button("button.bradipo-link", { onclick: () => { search(""); choose(placeOf(null, target), true); } }, now) : now);
    };
    const isEnabled = () => needs.every((key) => settings[key]);
    const context = {
      title, isEnabled,
      label: { "aria-labelledby": titleId, "aria-describedby": detailId },
      refresh: (refresh) => refreshers.push(refresh),
      setProblem: (words) => { problem = words; showDetail(); if (words) say(words); },
    };
    // A fieldset greys out every control in it at once.
    const parts = [el("fieldset.bradipo-control", {}, ...control(context)), below && el("fieldset", {}, ...below(context))].filter(Boolean);
    const node = el("div.bradipo-setting", {}, el("div.bradipo-row", {},
      el("div.bradipo-label", {}, el("span.bradipo-title", { id: titleId }, title), ...(info ? infoButton(title, info) : []), detailNode),
      parts[0]), parts[1] ?? null);
    refreshers.push(showDetail, () => {
      for (const part of parts) part.disabled = !isEnabled();
      node.toggleAttribute("data-disabled", !isEnabled());
    });
    pane.rows.set(setting, node);
    return node;
  }

  /** The button beside a title that says more in a popover, which closes with a click elsewhere or Esc. */
  function infoButton(title, info) {
    const popover = el("div.bradipo-popover", { popover: "auto" }, ...rich(info));
    const opener = button("button.bradipo-info", { "aria-label": `${title}, more information` }, icon("settings-info.circle"));
    opener.popoverTargetElement = popover;
    const close = () => popover.hidePopover();
    popover.addEventListener("beforetoggle", ({ newState }) => {
      const change = newState === "open" ? addEventListener : removeEventListener;
      change("scroll", close, true);
      change("resize", close);
      // Once it's there to be measured, and before it's drawn.
      if (newState === "open") requestAnimationFrame(place);
    });
    function place() {
      const { left, width, top, bottom } = opener.getBoundingClientRect(), middle = left + width / 2, arrow = 11;
      const x = clamp(middle - popover.offsetWidth / 2, 8, root.clientWidth - popover.offsetWidth - 8);
      const isAbove = bottom + arrow + popover.offsetHeight > innerHeight && top - arrow - popover.offsetHeight > 0;
      popover.toggleAttribute("data-above", isAbove);
      popover.style.left = `${x}px`;
      popover.style.top = `${isAbove ? top - arrow - popover.offsetHeight : bottom + arrow}px`;
      popover.style.setProperty("--arrow", `${middle - x}px`);
    }
    return [opener, popover];
  }

  function openSettings() {
    showSection(section);
    if (!tour.scrollTo(section)) pane.node.scrollIntoView({ block: "center", behavior: reducesMotion() ? "auto" : "smooth" });
    pane.tabs.find((tab) => tab.dataset.section === section).focus({ preventScroll: true });
  }

  // MARK: Tour

  /** Ties the blocks with `data-settings-section` to the sidebar, in both directions. */
  function startTour(blocks) {
    /** The sticky element that keeps the window in view as the page scrolls, if there's one at this size. */
    function pinnedElement() {
      let node = pane.node;
      while (node && getComputedStyle(node).position !== "sticky") node = node.parentElement;
      return node;
    }

    /** The height in the browser window at which a block is the current one: the middle, or the middle of what's left
     * by a pinned window that sits above the blocks, as on a phone. */
    function readingLine() {
      const isBeside = blocks[0].getBoundingClientRect().right <= pane.node.getBoundingClientRect().left + 1;
      const pinned = isBeside ? null : pinnedElement();
      const covered = pinned ? Math.min(innerHeight, parseFloat(getComputedStyle(pinned).top) + pinned.offsetHeight) : 0;
      return (covered + innerHeight) / 2;
    }

    const blockAtLine = () => {
      const line = readingLine();
      return blocks.find((node) => {
        const { top, bottom } = node.getBoundingClientRect();
        return top <= line && bottom > line;
      });
    };

    /** The block whose section was selected last. Another section can be chosen while the page stays at it, in a search
     * or in a window that isn't pinned, and shows until the page gets to another block. */
    let current = null;
    // While a click's own scroll is under way, the sections it passes aren't selected.
    let isFollowing = true, usesKeys = false, settled, frame = 0;
    const follow = () => { isFollowing = true; };
    for (const type of ["keydown", "input"]) addEventListener(type, () => { usesKeys = true; }, true);
    for (const type of ["wheel", "touchmove", "pointerdown"]) {
      addEventListener(type, () => { usesKeys = false; if (type !== "pointerdown") follow(); }, { passive: true, capture: true });
    }

    function update() {
      frame = 0;
      // Another section would take the control or the search that someone is using with the keyboard away from them.
      if (!isFollowing || (usesKeys && [pane.field, pane.panel].some((part) => part.contains(document.activeElement)))) return;
      const block = blockAtLine();
      if (!block || block === current) return;
      current = block;
      showSection(block.dataset.settingsSection);
    }

    function settleSoon() {
      clearTimeout(settled);
      settled = setTimeout(follow, 180);
    }

    for (const type of ["scroll", "resize"]) {
      addEventListener(type, () => {
        frame ||= requestAnimationFrame(update);
        if (!isFollowing) settleSoon();
      }, { passive: true });
    }

    return {
      /** Returns whether there was a block to scroll to. Without a pinned window, scrolling would take the window that
       * was just clicked out of view, so the page stays. */
      scrollTo(id) {
        const block = blocks.find((node) => node.dataset.settingsSection === id);
        if (!block || !pinnedElement()) {
          this.stay();
          return false;
        }
        current = block;
        const { top, height } = block.getBoundingClientRect();
        const line = readingLine();
        isFollowing = false;
        settleSoon();
        window.scrollTo({ top: scrollY + top + Math.min(height / 2, innerHeight - line) - line, behavior: reducesMotion() ? "auto" : "smooth" });
        return true;
      },
      /** Keeps what the window shows until the page gets to another block. */
      stay() { current = blockAtLine() ?? null; },
    };
  }

  // MARK: Start

  if (saved.pauseEnd > Date.now()) timer.pause(saved.pauseEnd, clock());
  applyLook();
  document.body.append(announcer, menu, glow, banner);
  const placeFor = (name) => document.querySelector(`[data-bradipo="${name}"]`);
  placeFor("status-item").append(statusItem);
  mountSettings(placeFor("settings"));
  mountNotes(placeFor("settings-note"));
  const tour = startTour([...document.querySelectorAll("[data-settings-section]")]);
  tick();
  document.addEventListener("visibilitychange", tick);
  addEventListener("pageshow", tick);

  return { openMenu, say };
})();

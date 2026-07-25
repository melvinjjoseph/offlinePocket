---
name: OmniVault Digital Design System
colors:
  surface: '#111318'
  surface-dim: '#111318'
  surface-bright: '#37393e'
  surface-container-lowest: '#0c0e12'
  surface-container-low: '#1a1c20'
  surface-container: '#1e2024'
  surface-container-high: '#282a2e'
  surface-container-highest: '#333539'
  on-surface: '#e2e2e8'
  on-surface-variant: '#b9caca'
  inverse-surface: '#e2e2e8'
  inverse-on-surface: '#2e3035'
  outline: '#849495'
  outline-variant: '#3a494a'
  surface-tint: '#00dce5'
  primary: '#e9feff'
  on-primary: '#003739'
  primary-container: '#00f5ff'
  on-primary-container: '#006c71'
  inverse-primary: '#00696e'
  secondary: '#c3c6cf'
  on-secondary: '#2d3137'
  secondary-container: '#454950'
  on-secondary-container: '#b5b8c1'
  tertiary: '#f0fcff'
  on-tertiary: '#00363d'
  tertiary-container: '#85edff'
  on-tertiary-container: '#006c79'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#63f7ff'
  primary-fixed-dim: '#00dce5'
  on-primary-fixed: '#002021'
  on-primary-fixed-variant: '#004f53'
  secondary-fixed: '#dfe2eb'
  secondary-fixed-dim: '#c3c6cf'
  on-secondary-fixed: '#181c22'
  on-secondary-fixed-variant: '#43474e'
  tertiary-fixed: '#9cf0ff'
  tertiary-fixed-dim: '#00daf3'
  on-tertiary-fixed: '#001f24'
  on-tertiary-fixed-variant: '#004f58'
  background: '#111318'
  on-background: '#e2e2e8'
  surface-variant: '#333539'
typography:
  display-lg:
    fontFamily: Inter
    fontSize: 32px
    fontWeight: '800'
    lineHeight: 40px
    letterSpacing: -0.02em
  headline-md:
    fontFamily: Inter
    fontSize: 24px
    fontWeight: '700'
    lineHeight: 32px
    letterSpacing: -0.01em
  title-md:
    fontFamily: Inter
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
    letterSpacing: '0'
  body-base:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
    letterSpacing: '0'
  body-mono:
    fontFamily: JetBrains Mono
    fontSize: 15px
    fontWeight: '500'
    lineHeight: 22px
    letterSpacing: 0.05em
  label-mono:
    fontFamily: JetBrains Mono
    fontSize: 13px
    fontWeight: '400'
    lineHeight: 18px
    letterSpacing: 0.08em
  label-caps:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '700'
    lineHeight: 16px
    letterSpacing: 0.06em
  display-lg-mobile:
    fontFamily: Inter
    fontSize: 28px
    fontWeight: '800'
    lineHeight: 36px
    letterSpacing: -0.02em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  unit: 4px
  xs: 4px
  sm: 8px
  md: 16px
  lg: 24px
  xl: 32px
  margin-mobile: 16px
  gutter: 16px
---

## Brand & Style
The design system is centered on the concept of a "Digital Vault"—a high-security, high-fidelity environment that feels like a piece of precision military hardware. The brand personality is trustworthy, technical, and sophisticated, aiming to evoke a sense of absolute privacy and data integrity.

The visual style is a fusion of **Minimalism** and **Glassmorphism**, set against a deep obsidian backdrop. It utilizes "Cyber Teal" as a surgical accent color to guide user actions. The aesthetic is "Dark Mode by Default," leveraging the pitch-black void of OLED screens to minimize ambient light bleed and reinforce the feeling of a secluded, offline space. High-contrast text and glowing interactive elements ensure the UI feels alive yet secure.

## Colors
The palette is engineered for high-contrast legibility and security focus. 

- **Primary (Cyber Teal):** Reserved for critical actions, active states, and biometric indicators.
- **Secondary (Vault Surface):** Used for base containers and card backgrounds to provide subtle separation from the void.
- **Tertiary (Electric Cyan):** Used for micro-interactions, progress bars, and secondary highlights.
- **Neutral (Obsidian):** The foundation of the app, providing a true-black background for battery efficiency and privacy.

**Functional States:**
- **Success:** #00E676 (Shield Pass)
- **Error:** #FF5252 (Security Breach/Fail)
- **Warning:** #FFB300 (System Alert/Countdown)
- **Outline:** #30363D (Hairline Slate) for defining structure without adding bulk.

## Typography
Typography is split into two functional roles:
1.  **UI Navigation & Labels (Inter):** A modern sans-serif used for hierarchical clarity and readability.
2.  **Sensitive Data (JetBrains Mono):** A monospaced typeface used for card numbers, keys, and IDs. The fixed pitch ensures that data does not "jump" when toggling visibility or during decryption animations.

All text must maintain a high contrast ratio against the obsidian background. Use `label-caps` for category headers to create a "technical file" look.

## Layout & Spacing
This design system utilizes a **fluid grid** model optimized for one-handed mobile use. The layout philosophy centers on a single-column vertical flow to maximize data focus.

- **Margins:** 16px lateral safe zones on mobile.
- **Gutter:** 16px between logical elements.
- **Rhythm:** An 8px vertical rhythm is used for card list density, while 24px-32px gaps are used to separate major functional sections (e.g., "Recently Accessed" vs "All Items").
- **Touch Targets:** All interactive elements must adhere to a minimum 48x48px touch area, regardless of visual size.

## Elevation & Depth
Depth is conveyed through **Tonal Layers** and **Subtle Glassmorphism** rather than traditional drop shadows.

- **Level 0 (Background):** Obsidian (#080A0E) - The base of the vault.
- **Level 1 (Containers):** Vault Surface (#0D1117) - Standard cards and tiles.
- **Level 2 (Active/Modal):** Glass Container (#161B22) - Elevated inputs, bottom sheets, and dialogs.
- **Glassmorphic Effect:** For floating elements, use a 15% opacity tint with a 20px background blur and a 1px "Hairline Slate" (#30363D) border to simulate a thick glass panel.
- **Interactive Glow:** Primary buttons and biometric icons use an outer cyan glow (blur: 12px, opacity: 0.3) to indicate "Ready" or "Active" states.

## Shapes
The shape language is "Softly Technical." Large 16px corner radii on containers provide a premium, modern feel, while smaller 12px radii on internal inputs maintain a sense of structural precision.

- **Cards/Modals:** 16px (rounded-lg).
- **Inputs:** 12px (rounded-md).
- **Pills/Badges:** Full (rounded-full) for status indicators and category counts.

## Components

### Buttons
- **Primary Cyber CTA:** Filled #00F5FF with #001A22 text. 16px radius. On touch, apply a 4px cyan inner glow.
- **Outlined Security:** 1.5px border in #30363D or #00F5FF. High-contrast white text.

### Vault Card Tiles
- **Structure:** 16px rounded #0D1117 container with a 1px slate border. 
- **Content:** Left-aligned icon in a circular slate frame, followed by Title (Inter Title-MD) and Metadata (Inter Label-Caps).

### Masked Fields (The "Vault Field")
- **Behavior:** Values are hidden by default. A prominent "Eye" icon triggers a reveal.
- **Typography:** Value always uses `body-mono` for character-count consistency.
- **Feedback:** Upon "Copy," provide a brief "Shield Success" green glow on the border and a toast message indicating the 45-second auto-clear timer.

### Inputs
- Filled #161B22 background with a 1px #30363D border that transitions to Cyber Teal on focus.

### Biometric Auth Gate
- A centered, pulsing fingerprint icon in Cyber Teal. The background should be pure Obsidian to eliminate distractions during the authentication phase.
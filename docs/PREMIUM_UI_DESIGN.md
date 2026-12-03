# Premium UI Design System

The application now uses a consistent premium desktop-first visual language:

- Deep evergreen navigation with grouped modules and a clear active-route state.
- Emerald primary actions with restrained warm-gold highlights.
- Soft cool-grey workspace canvas, white elevated surfaces, rounded 12–20 px controls and panels.
- Consistent form fields, buttons, cards, dialogs, dividers and snackbars.
- Responsive sidebar/drawer navigation and keyboard shortcuts (Ctrl+1…Ctrl+9).
- Dashboard welcome banner, responsive metric cards, quick actions, recent activity and setup progress.
- Branded sign-in/setup frame and light/dark theme support.
- Tamil font fallback retained for Windows systems.

The dashboard metrics intentionally display the real local dashboard summary fields. They are not relabelled as sales or revenue unless the underlying repository supplies those figures.

## Visual QA checklist

Before commercial release, run on Windows at 1366×768, 1600×900 and 1920×1080, and on Android at phone and tablet widths:

- Verify sidebar scrolling with every permission combination.
- Verify selected navigation state for nested routes.
- Check long business names and Tamil text for overflow.
- Check POS scan field focus and cart layout at 100%, 125% and 150% Windows scaling.
- Check dialogs, tables, empty states, loading states and validation errors in light and dark themes.
- Verify thermal-printer output separately; screen styling does not guarantee printer layout.

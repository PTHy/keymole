# Keymole app target

AppKit menu bar app plus the `keymole` CLI, in one executable. Storage, crypto, and parsing live in `../KeymoleCore/`; this target only drives UI, panels, and commands.

## Layout

| Folder | Files | Role |
|---|---|---|
| `App/` | `main.swift`, `KeymoleApp.swift`, `RefViewModel.swift`, `Preferences.swift`, `LLMIntegration.swift` | Entry point, app delegate and status item, the single view model, `UserDefaults` settings and legacy preference migration, the bundled `keymole` skill and its installer |
| `CLI/` | `CLI.swift`, `HandoffDialog.swift` | `main.swift` dispatches here when the first argument is in `CLI.commands`; otherwise the menu bar app starts. `handoff` reads the value through an `NSAlert` secure field, never from arguments |
| `Panel/` | `KeymoleApp+Panel.swift`, `PanelSizeAnimator.swift` | Opening, closing, sizing, and outside-click handling of the main panel; `PanelClipView` rounds and clips the hosting view |
| `Guide/` | `OnboardingGuide.swift`, `FloatingGuidePanel.swift` | `GuideStep` copy and order, the coach bubble, and the child panel that floats it |
| `Input/` | `SecretInput.swift`, `InputSourceGuard.swift` | AppKit secure text input (no copy/cut); switches to an ASCII-capable input source while typing and restores the previous one |
| `Views/` | `MenuView.swift`, `SecretField.swift`, `HistoryViews.swift`, `SettingsViews.swift`, `ButtonStyles.swift` | SwiftUI panel content: root view, input field, saved-key list, settings, shared buttons and cursor modifiers |

## Panel flow

```
NSStatusItem click ─► togglePanel ─► openPanel
                                        │ model.prepareForOpen
                                        │ hostingView.setFrameSize(fittingSize)
                                        │ panel.setFrame(collapsedHeight or full) ─► makeKeyAndOrderFront
                                        ▼
MenuView height change ─► schedulePanelFit ─► fitPanelToContent ─► PanelSizeAnimator.resize
                                                                 └► updateGuide ─► FloatingGuidePanel.present
outside click / Esc / other app active / resign key ─► closePanel ─► orderOut (panel is reused)
```

- `KeyPanel` is a borderless `.nonactivatingPanel` that can become key; the app runs as `.accessory`.
- Window height and hosting-view height are managed separately: `collapsedHeight` comes from `MenuView`, the hosting view frame from `fittingSize`. Change both paths together.
- `schedulePanelFit` is skipped while the panel is hidden; `openPanel` recomputes size on every open.

## Rules for this target

- `KeymoleApp` members are internal so the `+Panel` extension can reach them; keep panel logic in `Panel/`, not in the delegate file.
- Views in `Views/` are internal but used only by `MenuView`; do not grow new cross-view dependencies on them.
- All user-visible strings use `L(ko, en, ja, zhHans)`. Guide copy changes must update `docs/ONBOARDING.md` and README.
- The guide never writes to Keychain or the clipboard; demo state lives in `RefViewModel` and is cleared on finish or skip.

- Handoff displays captured protection, requires confirmation when off, and closes expired requests without saving. Keep its timer active in the modal run loop. The bundled skill must allow a shell timeout longer than the request deadline.
- LLMIntegration owns bundled text; SkillInstaller in Core owns validated filesystem operations.

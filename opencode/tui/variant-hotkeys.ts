import { Plugin } from "@opencode/plugin/tui"

const shortcuts = [
  { bind: "alt+1", variant: "low" },
  { bind: "alt+2", variant: "medium" },
  { bind: "alt+3", variant: "high" },
  { bind: "alt+4", variant: "xhigh" },
]

export default Plugin.define({
  id: "local.variant-hotkeys",
  setup(context) {
    context.keymap.layer(() => ({
      mode: "global",
      commands: shortcuts.map(({ bind, variant }) => ({
        id: `local.variant-hotkeys.${variant}`,
        title: `Set reasoning effort: ${variant}`,
        bind,
        run() {
          if (context.ui.model.variant.set(variant)) return
          context.ui.toast.show({
            message: `The current model does not offer the "${variant}" variant.`,
            variant: "warning",
          })
        },
      })),
    }))
  },
})

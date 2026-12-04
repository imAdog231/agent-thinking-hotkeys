const { Command, Plugin } = require("@opencode/plugin/gui")

const MODEL_KEY = "alt+q"
const shortcuts = [
  { bind: "alt+1", variant: "low", label: "Low" },
  { bind: "alt+2", variant: "medium", label: "Medium" },
  { bind: "alt+3", variant: "high", label: "High" },
  { bind: "alt+4", variant: "xhigh", label: "Xhigh" },
]

exports.default = Plugin.define({
  os: ["windows"],
  setup(ctx) {
    ctx.add(Command, () => ({
      id: "model-picker",
      title: ctx.t("command.model.choose"),
      section: "model",
      bind: MODEL_KEY,
      editable: true,
      run() {
        if (!ctx.commands.run("model.choose")) return false
      },
    }))

    for (const { bind, variant, label } of shortcuts) {
      ctx.add(Command, () => {
        const composer = ctx.screen.current()?.composer

        return {
          id: `reasoning.${variant}`,
          title: `Set reasoning effort: ${label}`,
          section: "model",
          bind,
          editable: true,
          enabled: typeof composer?.setVariant === "function" && !!composer.model(),
          run() {
            const activeComposer = ctx.screen.current()?.composer
            if (!activeComposer?.setVariant) return false
            if (activeComposer.setVariant(variant)) return
            ctx.toast.show({
              variant: "error",
              title: `The current model does not offer ${label} reasoning effort.`,
            })
          },
        }
      })
    }
  },
})

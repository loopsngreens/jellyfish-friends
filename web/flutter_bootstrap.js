{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    wasmAllowList: { blink: true, webkit: true, gecko: true },
  },
  onEntrypointLoaded: async (initializer) => {
    const runner = await initializer.initializeEngine();
    await runner.runApp();
    document.getElementById('loading')?.remove();
  },
});

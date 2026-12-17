const { contextBridge, ipcRenderer } = require("electron");
contextBridge.exposeInMainWorld("scout", {
  call: (name, ...args) => ipcRenderer.invoke("scout", name, ...args),
  subscribe: (f) => {
    const handler = (_, d) => f(d);
    ipcRenderer.on("state", handler);
    return () => ipcRenderer.removeListener("state", handler);
  },
});

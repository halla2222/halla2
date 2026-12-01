(() => {
  "use strict";
  const bridge = window.HallaAndroid;
  if (!bridge) return;
  const pending = new Map();
  let nextId = 0;

  bridge.onmessage = ({ data }) => {
    const reply = JSON.parse(data);
    const callback = pending.get(reply.id);
    if (!callback) return;
    pending.delete(reply.id);
    clearTimeout(callback.timeout);
    if (reply.error) callback.reject(new Error(reply.error));
    else callback.resolve(reply.result);
  };

  // The shared interface uses this asynchronous host contract on both platforms.
  window.webkit = { messageHandlers: { halla: {
    postMessage(message) {
      const id = ++nextId;
      return new Promise((resolve, reject) => {
        const timeout = setTimeout(() => {
          pending.delete(id);
          reject(new Error("Android could not complete the request."));
        }, 5000);
        pending.set(id, { resolve, reject, timeout });
        bridge.postMessage(JSON.stringify({ ...message, id }));
      });
    }
  } } };
})();

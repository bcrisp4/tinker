import { readFileSync, writeFileSync } from "node:fs";
import { createFauxCore, fauxAssistantMessage, fauxText, fauxToolCall } from "@earendil-works/pi-ai";
import { Type } from "typebox";

export default function (pi) {
  const model = createFauxCore({ api: "demo-api", provider: "demo", models: [{ id: "fake" }] });
  const lastPrompt = (context) => {
    const message = context.messages.findLast((item) => item.role === "user");
    return typeof message.content === "string" ? message.content : message.content[0].text;
  };
  const respond = (context) => {
    const prompt = lastPrompt(context);
    if (prompt === "Recall") {
      const first = context.messages.find((item) => item.role === "user");
      const text = typeof first.content === "string" ? first.content : first.content[0].text;
      return fauxAssistantMessage("First request: " + text);
    }
    if (prompt.startsWith("Edit ")) {
      const name = prompt.slice(5);
      if (context.messages.at(-1).role === "toolResult") {
        return fauxAssistantMessage("Edited " + name);
      }
      return fauxAssistantMessage([fauxToolCall("revise", { name })], { stopReason: "toolUse" });
    }
    if (prompt === "Wait for me" || context.messages.filter((item) => item.role === "user").length === 1) {
      return fauxAssistantMessage([
        fauxText("Waiting for your signal."),
        fauxToolCall("hold", { prompt }),
      ], { stopReason: "toolUse" });
    }
    return fauxAssistantMessage("Received " + prompt);
  };
  model.setResponses([respond, respond, respond]);
  pi.registerTool({
    name: "revise", label: "Revise", description: "Append to the demo file",
    parameters: Type.Object({ name: Type.String() }),
    async execute(id, { name }) {
      const file = readFileSync("README.md", "utf8");
      writeFileSync("README.md", file + name + "\n");
      return { content: [{ type: "text", text: "Done" }], details: {} };
    },
  });
  pi.registerProvider("demo", {
    api: model.api, apiKey: "offline", baseUrl: "https://example.invalid",
    models: model.models, streamSimple: model.streamSimple,
  });
  pi.registerTool({
    name: "hold", label: "Wait", description: "Wait until cancelled",
    parameters: Type.Object({ prompt: Type.String() }),
    async execute(id, { prompt }, signal) {
      writeFileSync("started", prompt, { flag: "wx" });
      if (!signal.aborted) {
        await new Promise((resolve) => signal.addEventListener("abort", resolve, { once: true }));
      }
      writeFileSync("cancelled", prompt, { flag: "wx" });
      return { content: [{ type: "text", text: "Stopped" }], details: {} };
    },
  });
}

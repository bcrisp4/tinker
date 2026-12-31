import { writeFileSync } from "node:fs";
import { createFauxCore, fauxAssistantMessage, fauxText, fauxToolCall } from "@earendil-works/pi-ai";
import { Type } from "typebox";

export default function (pi) {
  const model = createFauxCore({ api: "demo-api", provider: "demo", models: [{ id: "fake" }] });
  const lastPrompt = (context) => {
    const message = context.messages.findLast((item) => item.role === "user");
    return typeof message.content === "string" ? message.content : message.content[0].text;
  };
  model.setResponses([
    (context) => fauxAssistantMessage([
      fauxText("Waiting for your signal."),
      fauxToolCall("hold", { prompt: lastPrompt(context) }),
    ], { stopReason: "toolUse" }),
    (context) => fauxAssistantMessage("Received " + lastPrompt(context)),
  ]);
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

import powerbi from "powerbi-visuals-api";
import IVisual = powerbi.extensibility.visual.IVisual;
import VisualConstructorOptions = powerbi.extensibility.visual.VisualConstructorOptions;
import VisualUpdateOptions = powerbi.extensibility.visual.VisualUpdateOptions;

const ENDPOINT = "http://127.0.0.1:5000/ask";

export class Visual implements IVisual {
    private readonly root: HTMLDivElement;
    private readonly question: HTMLTextAreaElement;
    private readonly button: HTMLButtonElement;
    private readonly result: HTMLDivElement;
    private controller?: AbortController;
    private disposed = false;

    constructor(options?: VisualConstructorOptions) {
        if (!options) throw new Error("Power BI visual host options are required.");
        this.root = document.createElement("div");
        this.root.className = "growsight-chat";

        const heading = document.createElement("h3");
        heading.textContent = "AskGrowSight";

        const note = document.createElement("p");
        note.className = "note";
        note.textContent = "Local AI assistant · simulated greenhouse data";

        const label = document.createElement("label");
        label.textContent = "Question";
        this.question = document.createElement("textarea");
        this.question.rows = 3;
        this.question.maxLength = 2000;
        this.question.placeholder = "How many high-risk batches are there?";
        label.appendChild(this.question);

        this.button = document.createElement("button");
        this.button.type = "button";
        this.button.textContent = "Ask";
        this.button.addEventListener("click", () => void this.ask());

        this.result = document.createElement("div");
        this.result.className = "answer";
        this.result.setAttribute("role", "status");
        this.result.setAttribute("aria-live", "polite");
        this.result.textContent = "Start the local GrowSight API and Ollama to ask a question.";

        this.root.append(heading, note, label, this.button, this.result);
        options.element.appendChild(this.root);
    }

    public update(options: VisualUpdateOptions): void {
        this.root.style.width = Math.max(0, options.viewport.width) + "px";
        this.root.style.height = Math.max(0, options.viewport.height) + "px";
    }

    private async ask(): Promise<void> {
        const question = this.question.value.trim();
        if (!question) {
            this.result.textContent = "Enter a question first.";
            return;
        }
        if (this.button.disabled || this.disposed) return;
        this.button.disabled = true;
        this.result.textContent = "Waiting for the local assistant…";
        const controller = new AbortController();
        this.controller = controller;
        const timeout = window.setTimeout(() => controller.abort(), 190000);
        try {
            const response = await fetch(ENDPOINT, {
                method: "POST",
                headers: {"Content-Type": "application/json"},
                body: JSON.stringify({question}),
                signal: controller.signal
            });
            const data = await response.json() as {answer?: unknown; error?: unknown};
            if (this.disposed) return;
            if (!response.ok) {
                this.result.textContent = typeof data.error === "string" ? data.error : "Local API error.";
            } else {
                this.result.textContent = typeof data.answer === "string" ? data.answer : "No answer received.";
            }
        } catch {
            if (!this.disposed) {
                this.result.textContent = "Could not reach the local assistant. Check Flask, Ollama and Power BI network permissions.";
            }
        } finally {
            window.clearTimeout(timeout);
            if (!this.disposed) this.button.disabled = false;
            if (this.controller === controller) this.controller = undefined;
        }
    }

    public destroy(): void {
        this.disposed = true;
        this.controller?.abort();
        this.root.remove();
    }
}

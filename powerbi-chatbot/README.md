# AskGrowSight visual (replacement source)

This is a newly implemented Power BI custom visual using TypeScript and the Power BI Visuals SDK. It recreates the essential question/answer interface and is **not** recovered source from the original report. It has a new visual GUID, so it must be imported manually; it will not silently replace a previously embedded visual.

## Build

With Node.js 20 and npm installed, from this directory:

```shell
npm install
npm run typecheck
npm run package
```

Import the resulting `dist/*.pbiviz` file into Power BI Desktop using **Import a visual from a file**, then add the visual to a report page. It does not require a data field. Start the local Python API and Ollama as described in the main README. Try the prompt "How many high-risk batches are there?" and expect a database-backed count of 33 for the canonical demo. Allow the local network request only in an environment you control.

The visual requests access only to `http://127.0.0.1:5000` and posts the question as JSON. It does not send report data or current filter selections; responses appear as plain text. Power BI Desktop, service settings, browser sandbox/security policies and tenant restrictions may block loopback HTTP access. It has not been manually tested inside Power BI Desktop. Do not expose the local API publicly or disable browser security. The standalone Streamlit example can be used for the non-database reference-only chatbot if visual network access is blocked.

See [Power BI visual capabilities](https://learn.microsoft.com/en-us/power-bi/developer/visuals/capabilities) and [packaging instructions](https://learn.microsoft.com/en-us/power-bi/developer/visuals/package-visual).

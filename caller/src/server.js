'use strict';
const axios = require('axios');
const { DefaultAzureCredential } = require('@azure/identity');
const { createApp } = require('./app');

const endpoint = (process.env.AZURE_AI_PROJECT_ENDPOINT || '').replace(/\/$/, '');
const agentName = process.env.AGENT_NAME || 'stock-advisor';
const apiVersion = process.env.AGENT_API_VERSION || 'v1';
if (!endpoint) throw new Error('AZURE_AI_PROJECT_ENDPOINT is required');
const agentUrl = `${endpoint}/agents/${agentName}/endpoint/protocols/openai/responses?api-version=${apiVersion}`;

const credential = new DefaultAzureCredential();
// Called per request; the credential caches and refreshes tokens itself.
const getToken = async () => (await credential.getToken('https://ai.azure.com/.default')).token;

const app = createApp({ getToken, httpPost: (url, body, opts) => axios.post(url, body, opts), agentUrl });
const port = Number(process.env.PORT || 8080);
app.listen(port, () => console.log(`agent-caller listening on ${port} -> ${agentUrl}`));

// Entry point. Lambda Web Functions always load index.js and expect it to
// start an HTTP server on the address given in AWS_LAMBDA_HTTP_ENDPOINT.
import { LambdaClient, InvokeCommand } from '@aws-sdk/client-lambda';
import { createApp } from './app.js';

const { VALIDATOR_FUNCTION, VALIDATOR_REGION = 'eu-west-1' } = process.env;

// Calls the Lab 1 function with { "sequence": ... }, exactly like event.json.
function lambdaInvoker() {
  const client = new LambdaClient({ region: VALIDATOR_REGION });
  return async (sequence) => {
    const out = await client.send(new InvokeCommand({
      FunctionName: VALIDATOR_FUNCTION,
      Payload: JSON.stringify({ sequence }),
    }));
    const payload = JSON.parse(Buffer.from(out.Payload).toString());
    if (out.FunctionError) throw new Error(`${VALIDATOR_FUNCTION}: ${payload.errorMessage}`);
    return payload.body;
  };
}

// Without VALIDATOR_FUNCTION (on your laptop) the same counting runs locally,
// so the page works before anything is deployed.
const localInvoker = async (sequence) => ({
  sequence_length: sequence.length,
  nucleotide_counts: Object.fromEntries([...'ACGT'].map((b) => [b, sequence.split(b).length - 1])),
});

const invoke = VALIDATOR_FUNCTION ? lambdaInvoker() : localInvoker;
const [host, port] = (process.env.AWS_LAMBDA_HTTP_ENDPOINT || '127.0.0.1:3000').split(':');

createApp({ invoke }).listen(Number(port), host, () => {
  console.log(`Listening on http://${host}:${port}, validator: ${VALIDATOR_FUNCTION ?? 'local stand-in'}`);
});

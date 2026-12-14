/**
 * AWS Bedrock AI Completion Service
 *
 * Invokes Bedrock models (e.g. Claude, Llama, Titan) if AWS credentials are set,
 * or signals local fallback.
 */

let BedrockRuntimeClient, InvokeModelCommand;
try {
  const sdk = require('@aws-sdk/client-bedrock-runtime');
  BedrockRuntimeClient = sdk.BedrockRuntimeClient;
  InvokeModelCommand = sdk.InvokeModelCommand;
} catch (e) {
  console.warn('AWS Bedrock Runtime SDK not loaded. Dynamic fallback will be active.');
}

class BedrockService {
  constructor() {
    this.isConfigured = !!(
      BedrockRuntimeClient &&
      process.env.AWS_ACCESS_KEY_ID &&
      process.env.AWS_SECRET_ACCESS_KEY &&
      process.env.AWS_REGION
    );

    this.modelId = process.env.AWS_BEDROCK_MODEL_ID || 'anthropic.claude-3-haiku-20240307-v1:0';
    this.timeoutMs = parseInt(process.env.BEDROCK_TIMEOUT_MS || '8000', 10);

    if (this.isConfigured) {
      try {
        this.client = new BedrockRuntimeClient({
          region: process.env.AWS_REGION,
          credentials: {
            accessKeyId: process.env.AWS_ACCESS_KEY_ID,
            secretAccessKey: process.env.AWS_SECRET_ACCESS_KEY,
          },
        });
        console.log(`[BedrockService] Initialized Bedrock Client targeting model: ${this.modelId}`);
      } catch (e) {
        console.error('[BedrockService] Failed to initialize Bedrock client:', e.message);
        this.isConfigured = false;
      }
    } else {
      console.log(
        '[BedrockService] AWS credentials not fully set or SDK missing. Relying on local sports science fallback.'
      );
    }
  }

  /**
   * Invokes AWS Bedrock for text completion.
   * @param {string} prompt - User message / context description
   * @param {string} systemPrompt - Prompt instructions for system behavior
   * @param {{ timeoutMs?: number }} [options] - Optional invocation overrides
   * @returns {Promise<string|null>} Generated response string, or null to trigger local fallback.
   */
  async getCompletion(prompt, systemPrompt = '', options = {}) {
    if (!this.isConfigured || !this.client) {
      return null;
    }

    const effectiveTimeout =
      Number.isFinite(options?.timeoutMs) && options.timeoutMs > 0
        ? options.timeoutMs
        : this.timeoutMs;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), effectiveTimeout);

    try {
      let body;

      // Choose request payload schema based on model family
      if (this.modelId.includes('anthropic.claude')) {
        body = JSON.stringify({
          anthropic_version: 'bedrock-2023-05-31',
          max_tokens: 500,
          system: systemPrompt,
          messages: [
            {
              role: 'user',
              content: [
                {
                  type: 'text',
                  text: prompt,
                },
              ],
            },
          ],
          temperature: 0.7,
        });
      } else if (this.modelId.includes('meta.llama')) {
        body = JSON.stringify({
          prompt: systemPrompt
            ? `${systemPrompt}\n\nUser: ${prompt}\nAssistant:`
            : `User: ${prompt}\nAssistant:`,
          max_gen_len: 500,
          temperature: 0.7,
        });
      } else {
        // Amazon Titan or default fallback
        body = JSON.stringify({
          inputText: systemPrompt ? `${systemPrompt}\n\n${prompt}` : prompt,
          textGenerationConfig: {
            maxTokenCount: 500,
            temperature: 0.7,
          },
        });
      }

      const command = new InvokeModelCommand({
        modelId: this.modelId,
        contentType: 'application/json',
        accept: 'application/json',
        body: body,
      });

      const response = await this.client.send(command, {
        abortSignal: controller.signal,
      });
      const responseBody = JSON.parse(new TextDecoder('utf-8').decode(response.body));

      // Parse output based on model family
      if (this.modelId.includes('anthropic.claude')) {
        return responseBody.content[0].text.trim();
      } else if (this.modelId.includes('meta.llama')) {
        return responseBody.generation.trim();
      } else {
        return responseBody.results[0].outputText.trim();
      }
    } catch (error) {
      if (error?.name === 'AbortError' || controller.signal.aborted) {
        console.warn(
          `[BedrockService] Request timed out after ${effectiveTimeout}ms; falling back.`
        );
        return null;
      }
      console.error('[BedrockService] Error invoking model:', error.message);
      return null; // Graceful fallback
    } finally {
      clearTimeout(timer);
    }
  }
}

module.exports = new BedrockService();

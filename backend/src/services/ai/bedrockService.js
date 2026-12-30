/**
 * AWS Bedrock AI Completion Service
 *
 * Invokes Anthropic Claude via Bedrock InvokeModelCommand if AWS credentials
 * are set, or signals local fallback.
 */

const { isProductionLikeEnv } = require('../../utils/runtimeEnv');

const DEFAULT_BEDROCK_MODEL_ID = 'eu.anthropic.claude-haiku-4-5-20251001-v1:0';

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
    const hasStaticCreds = !!(process.env.AWS_ACCESS_KEY_ID && process.env.AWS_SECRET_ACCESS_KEY);
    const hasIamRoleEnv = !!(
      process.env.AWS_CONTAINER_CREDENTIALS_RELATIVE_URI ||
      process.env.AWS_CONTAINER_CREDENTIALS_FULL_URI ||
      process.env.AWS_WEB_IDENTITY_TOKEN_FILE ||
      isProductionLikeEnv()
    );
    this.isConfigured = !!(
      BedrockRuntimeClient &&
      process.env.AWS_REGION &&
      (hasStaticCreds || hasIamRoleEnv)
    );

    this.DEFAULT_BEDROCK_MODEL_ID = DEFAULT_BEDROCK_MODEL_ID;
    this.modelId = process.env.AWS_BEDROCK_MODEL_ID || DEFAULT_BEDROCK_MODEL_ID;
    this.timeoutMs = parseInt(process.env.BEDROCK_TIMEOUT_MS || '8000', 10);

    if (this.isConfigured) {
      try {
        /** @type {{ region: string | undefined; credentials?: { accessKeyId: string; secretAccessKey: string } }} */
        const clientConfig = { region: process.env.AWS_REGION };
        if (hasStaticCreds) {
          clientConfig.credentials = {
            accessKeyId: /** @type {string} */ (process.env.AWS_ACCESS_KEY_ID),
            secretAccessKey: /** @type {string} */ (process.env.AWS_SECRET_ACCESS_KEY),
          };
        }
        this.client = new BedrockRuntimeClient(clientConfig);
        console.log(
          `[BedrockService] Initialized Bedrock Client (${hasStaticCreds ? 'static credentials' : 'IAM role chain'}) targeting model: ${this.modelId}`
        );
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
   * Builds a sanitized Anthropic Claude messages turn array ending with `prompt`.
   * @param {string} prompt
   * @param {Array<{ role?: string, content?: string }>} [historyMessages]
   * @returns {Array<{ role: 'user' | 'assistant', content: Array<{ type: 'text', text: string }> }>}
   */
  _buildClaudeMessages(prompt, historyMessages = []) {
    const turns = [];
    if (Array.isArray(historyMessages)) {
      for (const item of historyMessages) {
        const role =
          item?.role === 'assistant' ? 'assistant' : item?.role === 'user' ? 'user' : null;
        const text = typeof item?.content === 'string' ? item.content.trim() : '';
        if (!role || !text) continue;
        if (turns.length === 0 && role !== 'user') continue;
        const last = turns[turns.length - 1];
        if (last && last.role === role) {
          last.text = `${last.text}\n${text}`;
        } else {
          turns.push({ role, text });
        }
      }
    }

    const last = turns[turns.length - 1];
    if (last && last.role === 'user') {
      if (last.text !== prompt.trim()) {
        last.text = `${last.text}\n${prompt}`;
      }
    } else {
      turns.push({ role: 'user', text: prompt });
    }

    return turns.map((t) => ({
      role: t.role,
      content: [{ type: 'text', text: t.text }],
    }));
  }

  /**
   * Invokes AWS Bedrock Anthropic Claude for text completion.
   * @param {string} prompt - User message / context description
   * @param {string} systemPrompt - Prompt instructions for system behavior
   * @param {{ timeoutMs?: number, messages?: Array<{ role: 'user' | 'assistant', content: string }> }} [options] - Optional invocation overrides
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
    const historyMessages = Array.isArray(options?.messages) ? options.messages : [];
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), effectiveTimeout);

    try {
      const body = JSON.stringify({
        anthropic_version: 'bedrock-2023-05-31',
        max_tokens: 500,
        system: systemPrompt,
        messages: this._buildClaudeMessages(prompt, historyMessages),
        temperature: 0.7,
      });

      const commandInput = {
        modelId: this.modelId,
        contentType: 'application/json',
        accept: 'application/json',
        body: body,
      };
      const guardrailId = (process.env.AWS_BEDROCK_GUARDRAIL_ID || '').trim();
      const guardrailVersion = (process.env.AWS_BEDROCK_GUARDRAIL_VERSION || '').trim();
      if (guardrailId && guardrailVersion) {
        commandInput.guardrailIdentifier = guardrailId;
        commandInput.guardrailVersion = guardrailVersion;
      } else if (isProductionLikeEnv()) {
        console.warn(
          '[BedrockService] Refusing unguarded Bedrock call in production: AWS_BEDROCK_GUARDRAIL_ID/VERSION unset.'
        );
        return null;
      }

      const command = new InvokeModelCommand(commandInput);

      const response = await this.client.send(command, {
        abortSignal: controller.signal,
      });
      const responseBody = JSON.parse(new TextDecoder('utf-8').decode(response.body));
      const firstText = responseBody?.content?.[0]?.text;
      return typeof firstText === 'string' ? firstText.trim() : null;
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

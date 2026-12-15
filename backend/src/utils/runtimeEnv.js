const LOCAL_DEV_ENVS = new Set(['development', 'dev', 'test', 'ci']);

/**
 * Returns true ONLY when NODE_ENV explicitly matches a known local/test/CI environment.
 * Unset, empty, staging, or unrecognized NODE_ENV values fail closed (production-like).
 * @param {...(string | undefined)} args
 * @returns {boolean}
 */
function isLocalDevEnv(...args) {
  const rawEnv = args.length > 0 ? args[0] : process.env.NODE_ENV;
  const normalized = String(rawEnv || '')
    .trim()
    .toLowerCase();
  return LOCAL_DEV_ENVS.has(normalized);
}

/**
 * Returns true whenever security controls must fail closed (production or any
 * unset/unrecognized environment override).
 * @param {...(string | undefined)} args
 * @returns {boolean}
 */
function isProductionLikeEnv(...args) {
  return !isLocalDevEnv(...args);
}

module.exports = {
  LOCAL_DEV_ENVS,
  isLocalDevEnv,
  isProductionLikeEnv,
};

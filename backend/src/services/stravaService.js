const https = require('https');
const axios = require('axios');
const config = require('../config/strava');
const StravaConnection = require('../models/StravaConnection');

const STRAVA_TIMEOUTS = Object.freeze({
  oauth: 6000,
  api: 8000,
  streams: 10000,
});

const stravaHttpsAgent = new https.Agent({
  keepAlive: true,
  keepAliveMsecs: 30000,
  maxSockets: 25,
  maxFreeSockets: 10,
});

const stravaHttpClient = axios.create({
  httpsAgent: stravaHttpsAgent,
  timeout: STRAVA_TIMEOUTS.api,
  headers: { Accept: 'application/json' },
});

const inFlightTokenRefreshes = new Map();

class StravaService {
  /**
   * Wrap Axios/network errors while preserving HTTP status & code for retry classification.
   */
  static _wrapError(message, error) {
    /** @type {Error & { response?: any; code?: any; cause?: unknown }} */
    const wrapped = new Error(message);
    if (error?.response) wrapped.response = error.response;
    if (error?.code) wrapped.code = error.code;
    wrapped.cause = error;
    return wrapped;
  }

  /**
   * Generate OAuth URL for Strava authorization
   * @param {string} userId
   * @param {{ codeChallenge?: string }} [options]
   */
  static getAuthUrl(userId, { codeChallenge } = {}) {
    const params = new URLSearchParams({
      client_id: config.strava.clientId,
      redirect_uri: config.strava.callbackUrl,
      response_type: 'code',
      scope: 'activity:read_all',
      approval_prompt: 'force',
      // Signed, expiring state. The raw user id used to travel here in the
      // clear, which let anyone craft an authorize URL for someone else's
      // account — see services/stravaState.js.
      state: require('./stravaState').createState(userId, { codeChallenge }),
    });

    return `${config.strava.authUrl}?${params.toString()}`;
  }

  /**
   * Exchange authorization code for tokens
   */
  static async exchangeCodeForTokens(code) {
    try {
      const response = await stravaHttpClient.post(
        config.strava.tokenUrl,
        {
          client_id: config.strava.clientId,
          client_secret: config.strava.clientSecret,
          code,
          grant_type: 'authorization_code',
        },
        { timeout: STRAVA_TIMEOUTS.oauth }
      );

      return {
        accessToken: response.data.access_token,
        refreshToken: response.data.refresh_token,
        expiresAt: new Date(response.data.expires_at * 1000),
        athleteId: response.data.athlete.id,
        athleteName: `${response.data.athlete.firstname} ${response.data.athlete.lastname}`,
        athleteAvatar: response.data.athlete.profile,
      };
    } catch (error) {
      console.error('Token exchange error:', error.response?.data || error.message);
      throw this._wrapError('Failed to exchange authorization code for tokens', error);
    }
  }

  /**
   * Refresh access token
   */
  static async refreshAccessToken(connection) {
    try {
      const response = await stravaHttpClient.post(
        config.strava.tokenUrl,
        {
          client_id: config.strava.clientId,
          client_secret: config.strava.clientSecret,
          refresh_token: connection.refresh_token,
          grant_type: 'refresh_token',
        },
        { timeout: STRAVA_TIMEOUTS.oauth }
      );

      return {
        accessToken: response.data.access_token,
        refreshToken: response.data.refresh_token,
        expiresAt: new Date(response.data.expires_at * 1000),
      };
    } catch (error) {
      console.error('Token refresh error:', error.response?.data || error.message);
      throw this._wrapError('Failed to refresh access token', error);
    }
  }

  /**
   * Get valid access token (refreshes if needed)
   */
  static async getValidAccessToken(connection) {
    if (await StravaConnection.isTokenExpiringSoon(connection)) {
      const refreshKey = String(
        connection.id || connection.strava_athlete_id || connection.refresh_token || ''
      );
      let refreshPromise = refreshKey ? inFlightTokenRefreshes.get(refreshKey) : null;
      if (!refreshPromise) {
        refreshPromise = (async () => {
          const newTokens = await this.refreshAccessToken(connection);
          await StravaConnection.updateTokens(connection.id, {
            accessToken: newTokens.accessToken,
            refreshToken: newTokens.refreshToken,
            tokenExpiresAt: newTokens.expiresAt,
          });
          return newTokens.accessToken;
        })().finally(() => {
          if (refreshKey) {
            inFlightTokenRefreshes.delete(refreshKey);
          }
        });
        if (refreshKey) {
          inFlightTokenRefreshes.set(refreshKey, refreshPromise);
        }
      }
      return refreshPromise;
    }
    return connection.access_token;
  }

  /**
   * Get athlete details from Strava
   */
  static async getAthlete(accessToken) {
    try {
      const response = await stravaHttpClient.get(`${config.strava.apiUrl}/athlete`, {
        headers: { Authorization: `Bearer ${accessToken}` },
        timeout: STRAVA_TIMEOUTS.api,
      });
      return response.data;
    } catch (error) {
      console.error('Get athlete error:', error.response?.data || error.message);
      throw this._wrapError('Failed to get athlete details', error);
    }
  }

  /**
   * Get activity details from Strava
   */
  static async getActivity(accessToken, activityId) {
    try {
      const response = await stravaHttpClient.get(
        `${config.strava.apiUrl}/activities/${activityId}`,
        {
          headers: { Authorization: `Bearer ${accessToken}` },
          params: { include_all_efforts: true },
          timeout: STRAVA_TIMEOUTS.api,
        }
      );
      return response.data;
    } catch (error) {
      console.error('Get activity error:', error.response?.data || error.message);
      throw this._wrapError('Failed to get activity details', error);
    }
  }

  /**
   * Get activity streams (detailed data for graphs)
   */
  static async getActivityStreams(accessToken, activityId) {
    try {
      const response = await stravaHttpClient.get(
        `${config.strava.apiUrl}/activities/${activityId}/streams`,
        {
          headers: { Authorization: `Bearer ${accessToken}` },
          params: {
            keys: 'time,distance,altitude,heartrate,velocity_smooth,watts,latlng',
            key_by_type: true,
          },
          timeout: STRAVA_TIMEOUTS.streams,
        }
      );
      return response.data;
    } catch (error) {
      console.error('Get streams error:', error.response?.data || error.message);
      throw this._wrapError('Failed to get activity streams', error);
    }
  }

  /**
   * List activities for authenticated athlete
   */
  static async listActivities(accessToken, { page = 1, perPage = 30 } = {}) {
    try {
      const response = await stravaHttpClient.get(`${config.strava.apiUrl}/athlete/activities`, {
        headers: { Authorization: `Bearer ${accessToken}` },
        params: { page, per_page: perPage },
        timeout: STRAVA_TIMEOUTS.api,
      });
      return response.data;
    } catch (error) {
      console.error('List activities error:', error.response?.data || error.message);
      throw this._wrapError('Failed to list activities', error);
    }
  }

  /**
   * Deauthorize the application on Strava's OAuth endpoint, refreshing expired
   * access tokens first when a refresh token is supplied.
   * @param {string} accessToken
   * @param {{ refreshToken?: string | null, tokenExpiresAt?: string | number | Date | null, expiresAt?: string | number | Date | null }} [options]
   */
  static async deauthorize(accessToken, options = {}) {
    const { refreshToken, tokenExpiresAt, expiresAt } = options || {};
    const effectiveExpiresAt = tokenExpiresAt ?? expiresAt;
    let effectiveToken = accessToken;

    try {
      const expiresMs = effectiveExpiresAt ? new Date(effectiveExpiresAt).getTime() : 0;
      const isExpired =
        !effectiveToken ||
        (Number.isFinite(expiresMs) && expiresMs > 0 && expiresMs <= Date.now() + 60 * 1000);
      if (isExpired && refreshToken) {
        const refreshed = await this.refreshAccessToken({ refresh_token: refreshToken });
        const freshToken = refreshed?.accessToken;
        if (freshToken) {
          effectiveToken = freshToken;
        }
      }
      if (!effectiveToken) {
        throw new Error('Missing Strava access token for deauthorization');
      }
      await stravaHttpClient.post(
        'https://www.strava.com/oauth/deauthorize',
        { access_token: effectiveToken },
        { timeout: STRAVA_TIMEOUTS.oauth }
      );
    } catch (error) {
      console.error('Deauthorize error:', error.response?.data || error.message);
      throw this._wrapError('Failed to deauthorize Strava access', error);
    }
  }
}

StravaService.stravaHttpClient = stravaHttpClient;
StravaService.stravaHttpsAgent = stravaHttpsAgent;
StravaService.STRAVA_TIMEOUTS = STRAVA_TIMEOUTS;

module.exports = StravaService;

/**
 * Strava Integration Test Script
 * Uses the provided access token to verify Strava API connectivity
 */

require('dotenv').config();
const axios = require('axios');

const STRAVA_TOKEN = 'REDACTED_STRAVA_ACCESS_TOKEN';
const STRAVA_API = 'https://www.strava.com/api/v3';

async function testStravaIntegration() {
  console.log('🧪 Testing Strava Integration...\n');

  try {
    // 1. Test: Get athlete info
    console.log('1. Fetching athlete info...');
    const athleteRes = await axios.get(`${STRAVA_API}/athlete`, {
      headers: { Authorization: `Bearer ${STRAVA_TOKEN}` }
    });

    const athlete = athleteRes.data;
    console.log(`   ✓ Logged in as: ${athlete.firstname} ${athlete.lastname}`);
    console.log(`   ✓ Athlete ID: ${athlete.id}`);
    console.log(`   ✓ City: ${athlete.city || 'N/A'}`);
    console.log(`   ✓ Country: ${athlete.country || 'N/A'}\n`);

    // 2. Test: Get recent activities
    console.log('2. Fetching recent activities...');
    const activitiesRes = await axios.get(`${STRAVA_API}/athlete/activities`, {
      headers: { Authorization: `Bearer ${STRAVA_TOKEN}` },
      params: { per_page: 5 }
    });

    const activities = activitiesRes.data;
    console.log(`   ✓ Found ${activities.length} recent activities\n`);

    if (activities.length > 0) {
      console.log('   Latest activities:');
      activities.slice(0, 3).forEach((a, i) => {
        const date = new Date(a.start_date).toLocaleDateString();
        const distance = (a.distance / 1000).toFixed(2);
        const time = formatDuration(a.moving_time);
        console.log(`   ${i + 1}. ${a.name}`);
        console.log(`      ${date} | ${distance} km | ${time}\n`);
      });
    }

    // 3. Test: Calculate training load for recent activities
    console.log('3. Calculating training loads...');
    activities.forEach(a => {
      const load = calculateTRIMP({
        distance: a.distance,
        moving_time: a.moving_time,
        average_heartrate: a.average_heartrate,
        max_heartrate: athlete.max_heart_rate || 185
      });
      console.log(`   ${a.name}: TRIMP = ${load}`);
    });

    console.log('\n✅ Strava Integration TEST PASSED!');
    console.log('\nYour Strava account is successfully connected.');
    console.log('You have 1 user (you) with activities synced.');

  } catch (error) {
    console.error('❌ Error:', error.response?.data || error.message);

    if (error.response?.status === 401) {
      console.error('\n⚠️ Token expired or invalid.');
      console.error('User needs to re-authenticate via OAuth flow.');
    }
  }
}

function calculateTRIMP({ distance, moving_time, average_heartrate, max_heartrate }) {
  if (average_heartrate && max_heartrate && max_heartrate > 0) {
    const hrPercent = ((average_heartrate - 50) / (max_heartrate - 50)) * 100;
    let zoneMultiplier = 1;
    if (hrPercent >= 50 && hrPercent < 60) zoneMultiplier = 1;
    else if (hrPercent >= 60 && hrPercent < 70) zoneMultiplier = 2;
    else if (hrPercent >= 70 && hrPercent < 80) zoneMultiplier = 3;
    else if (hrPercent >= 80 && hrPercent < 90) zoneMultiplier = 4;
    else if (hrPercent >= 90) zoneMultiplier = 5;

    const durationHours = moving_time / 3600;
    return Math.round(durationHours * hrPercent * zoneMultiplier);
  } else {
    const distanceKm = distance / 1000;
    const paceMinPerKm = distanceKm > 0 ? moving_time / 60 / distanceKm : 5;
    const paceEfficiency = Math.max(0.5, Math.min(2.0, 5 / paceMinPerKm));
    const durationHours = moving_time / 3600;
    return Math.round(distanceKm * paceEfficiency * durationHours / 100);
  }
}

function formatDuration(seconds) {
  const hrs = Math.floor(seconds / 3600);
  const mins = Math.floor((seconds % 3600) / 60);
  const secs = seconds % 60;
  if (hrs > 0) return `${hrs}h ${mins}m`;
  return `${mins}m ${secs}s`;
}

testStravaIntegration();

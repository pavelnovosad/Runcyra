const express = require('express');
const router = express.Router();
const rateLimiter = require('../middleware/rateLimiter');

const meetsReadLimiter = rateLimiter({ scope: 'meets-read', max: 60, windowMs: 60000 });

router.get('/', meetsReadLimiter, (req, res) => {
  try {
    const baseDateStr = typeof req.query.date === 'string' ? req.query.date : '';
    const baseDate = baseDateStr ? new Date(baseDateStr) : new Date();

    // Ensure baseDate is valid, otherwise fallback to current Date
    const now = isNaN(baseDate.getTime()) ? new Date() : baseDate;

    // Get start of day
    const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate());

    const addDays = (d, days) => {
      const result = new Date(d);
      result.setDate(result.getDate() + days);
      return result.toISOString();
    };

    const subtractDays = (d, days) => {
      const result = new Date(d);
      result.setDate(result.getDate() - days);
      return result.toISOString();
    };

    const meets = [
      {
        id: 'meet_czech_championships',
        name: 'Czech National Championships',
        venue: 'Tábor Arena',
        countryCode: 'CZE',
        date: subtractDays(startOfToday, 15),
        tier: 'nationalChampionship',
        events: ['100m', '400m', '1500m', 'Long Jump', 'Javelin Throw', 'Decathlon'],
        schedule: {
          '100m': '15:30',
          '400m': '16:15',
          '1500m': '17:00',
          'Long Jump': '14:45',
          'Javelin Throw': '15:00',
          Decathlon: '09:30',
        },
        weather: 'Cloudy, 19°C, Wind: 1.8 m/s',
        results: {
          '100m': [
            { rank: 1, athleteName: 'Jan Veleba', mark: '10.28', countryCode: 'CZE' },
            { rank: 2, athleteName: 'Zdeněk Stromšík', mark: '10.36', countryCode: 'CZE' },
            { rank: 3, athleteName: 'Dominik Záleský', mark: '10.42', countryCode: 'CZE' },
          ],
          'Javelin Throw': [
            { rank: 1, athleteName: 'Jakub Vadlejch', mark: '86.15m', countryCode: 'CZE' },
            { rank: 2, athleteName: 'Jaroslav Jílek', mark: '78.42m', countryCode: 'CZE' },
            { rank: 3, athleteName: 'Martin Konečný', mark: '74.12m', countryCode: 'CZE' },
          ],
          'Long Jump': [
            { rank: 1, athleteName: 'Radek Juška', mark: '8.12m', countryCode: 'CZE' },
            { rank: 2, athleteName: 'Petr Meindlschmid', mark: '7.92m', countryCode: 'CZE' },
            { rank: 3, athleteName: 'Jakub Bystroň', mark: '7.65m', countryCode: 'CZE' },
          ],
        },
      },
      {
        id: 'meet_ostrava_golden_spike',
        name: 'Zlatá Tretra Ostrava',
        venue: 'Městský Stadion Vítkovice',
        countryCode: 'CZE',
        date: subtractDays(startOfToday, 4),
        tier: 'continentalTourGold',
        events: ['100m', '800m', '1500m', 'Pole Vault', 'Long Jump', 'Javelin Throw'],
        schedule: {
          '100m': '18:15',
          '800m': '19:00',
          '1500m': '19:30',
          'Pole Vault': '17:00',
          'Long Jump': '17:30',
          'Javelin Throw': '18:30',
        },
        weather: 'Sunny, 24°C, Wind: 0.5 m/s',
        results: {
          '100m': [
            { rank: 1, athleteName: 'Akani Simbine', mark: '9.93', countryCode: 'RSA' },
            { rank: 2, athleteName: 'Ferdinand Omanyala', mark: '9.98', countryCode: 'KEN' },
            { rank: 3, athleteName: 'Zdeněk Stromšík', mark: '10.25', countryCode: 'CZE' },
          ],
          'Javelin Throw': [
            { rank: 1, athleteName: 'Jakub Vadlejch', mark: '88.36m', countryCode: 'CZE' },
            { rank: 2, athleteName: 'Neeraj Chopra', mark: '87.82m', countryCode: 'IND' },
            { rank: 3, athleteName: 'Julian Weber', mark: '86.42m', countryCode: 'GER' },
          ],
        },
      },
      {
        id: 'meet_prague_odlozil',
        name: 'Memorial Josefa Odložila',
        venue: 'Juliška Stadium, Prague',
        countryCode: 'CZE',
        date: startOfToday.toISOString(),
        tier: 'regional',
        events: ['100m', '400m', '1500m', 'Long Jump', 'Javelin Throw'],
        schedule: {
          '100m': '19:30',
          '400m': '19:55',
          '1500m': '20:15',
          'Long Jump': '18:45',
          'Javelin Throw': '19:00',
        },
        weather: 'Clear dusk, 21°C, Wind: 1.1 m/s',
        results: {
          '100m': [
            { rank: 1, athleteName: 'Dominik Záleský', mark: '10.31', countryCode: 'CZE' },
            { rank: 2, athleteName: 'Zdeněk Stromšík', mark: '10.34', countryCode: 'CZE' },
            { rank: 3, athleteName: 'Jan Veleba', mark: '10.39', countryCode: 'CZE' },
          ],
        },
      },
      {
        id: 'meet_monaco_herculis',
        name: 'Monaco Herculis',
        venue: 'Stade Louis II',
        countryCode: 'MON',
        date: addDays(startOfToday, 5),
        tier: 'diamondLeague',
        events: ['100m', '400m', '800m', '1500m', 'High Jump', 'Triple Jump', 'Javelin Throw'],
        schedule: {
          '100m': '20:15',
          '400m': '20:30',
          '800m': '20:45',
          '1500m': '21:05',
          'High Jump': '19:30',
          'Triple Jump': '19:40',
          'Javelin Throw': '19:45',
        },
        weather: 'Warm coastal night, 26°C, Wind: 0.2 m/s',
      },
      {
        id: 'meet_london_gp',
        name: 'London Grand Prix',
        venue: 'London Stadium',
        countryCode: 'GBR',
        date: addDays(startOfToday, 12),
        tier: 'diamondLeague',
        events: ['100m', '200m', '400m', '800m', 'Pole Vault', 'Long Jump', 'Shot Put'],
        schedule: {
          '100m': '15:10',
          '200m': '16:05',
          '400m': '15:40',
          '800m': '16:35',
          'Pole Vault': '14:00',
          'Long Jump': '14:15',
          'Shot Put': '14:30',
        },
        weather: 'Partly Cloudy, 18°C, Wind: 2.5 m/s',
      },
      {
        id: 'meet_zurich_weltklasse',
        name: 'Weltklasse Zürich',
        venue: 'Letzigrund Stadium',
        countryCode: 'SUI',
        date: addDays(startOfToday, 25),
        tier: 'diamondLeague',
        events: [
          '100m',
          '400m',
          '1500m',
          '3000m Steeplechase',
          'Long Jump',
          'Pole Vault',
          'Javelin Throw',
        ],
        schedule: {
          '100m': '20:05',
          '400m': '20:25',
          '1500m': '21:15',
          '3000m Steeplechase': '20:40',
          'Long Jump': '19:00',
          'Pole Vault': '18:30',
          'Javelin Throw': '19:45',
        },
        weather: 'Clear evening, 20°C, Wind: 0.8 m/s',
      },
      {
        id: 'meet_brussels_memorial',
        name: 'Memorial Van Damme (DL Final)',
        venue: 'King Baudouin Stadium, Brussels',
        countryCode: 'BEL',
        date: addDays(startOfToday, 40),
        tier: 'diamondLeague',
        events: [
          '100m',
          '200m',
          '400m',
          '800m',
          '1500m',
          'High Jump',
          'Triple Jump',
          'Long Jump',
          'Javelin Throw',
        ],
        schedule: {
          '100m': '20:45',
          '200m': '21:25',
          '400m': '20:15',
          '800m': '20:30',
          '1500m': '21:05',
          'High Jump': '19:00',
          'Triple Jump': '19:15',
          'Long Jump': '19:30',
          'Javelin Throw': '19:45',
        },
        weather: 'Mild evening, 17°C, Wind: 1.2 m/s',
      },
    ];

    res.json(meets);
  } catch (error) {
    console.error('[Meets] Failed to fetch meets:', error?.message || error);
    res.status(500).json({ error: 'Failed to load meets' });
  }
});

module.exports = router;

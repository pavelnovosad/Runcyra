'use strict';

const { parentPort, workerData } = require('worker_threads');
const { expandAndSerializeStreams } = require('./stravaStreamProcessor');

const result = expandAndSerializeStreams(workerData?.streams, workerData?.activityData);
parentPort.postMessage(result);

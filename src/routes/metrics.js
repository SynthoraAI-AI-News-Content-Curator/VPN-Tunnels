/**
 * Prometheus Metrics Endpoint
 */

const express = require('express');
const router = express.Router();
const { register } = require('../middleware/prometheus');

router.get('/', async (req, res) => {
  res.set('Content-Type', register.contentType);
  res.end(await register.metrics());
});

module.exports = router;

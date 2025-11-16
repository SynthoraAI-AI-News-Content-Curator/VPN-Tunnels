/**
 * Health Check Routes
 */

const express = require('express');
const router = express.Router();
const mongoose = require('mongoose');
const cache = require('../utils/cache');

/**
 * GET /health
 * Basic health check
 */
router.get('/', async (req, res) => {
  const health = {
    status: 'healthy',
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    environment: process.env.NODE_ENV || 'development',
    version: '1.0.0'
  };

  res.json(health);
});

/**
 * GET /health/detailed
 * Detailed health check including dependencies
 */
router.get('/detailed', async (req, res) => {
  const checks = {
    api: true,
    mongodb: false,
    redis: false,
    synthoraai: false
  };

  // Check MongoDB
  try {
    checks.mongodb = mongoose.connection.readyState === 1;
  } catch (error) {
    checks.mongodb = false;
  }

  // Check Redis
  try {
    const redisClient = cache.client();
    checks.redis = redisClient && redisClient.isOpen;
  } catch (error) {
    checks.redis = false;
  }

  // Check SynthoraAI backend
  try {
    const axios = require('axios');
    const response = await axios.get(
      `${process.env.SYNTHORAAI_BACKEND_URL}/health`,
      { timeout: 5000 }
    );
    checks.synthoraai = response.status === 200;
  } catch (error) {
    checks.synthoraai = false;
  }

  const allHealthy = Object.values(checks).every(check => check === true);

  res.status(allHealthy ? 200 : 503).json({
    status: allHealthy ? 'healthy' : 'degraded',
    timestamp: new Date().toISOString(),
    checks,
    uptime: process.uptime(),
    memory: process.memoryUsage(),
    version: '1.0.0'
  });
});

module.exports = router;

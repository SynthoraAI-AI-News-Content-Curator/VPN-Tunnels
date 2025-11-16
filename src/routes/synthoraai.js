/**
 * SynthoraAI Integration Routes
 *
 * Provides optimized access to SynthoraAI services through the VPN tunnel
 */

const express = require('express');
const axios = require('axios');
const router = express.Router();
const auth = require('../middleware/auth');
const logger = require('../utils/logger');
const cache = require('../utils/cache');

const SYNTHORAAI_BACKEND = process.env.SYNTHORAAI_BACKEND_URL;
const SYNTHORAAI_FRONTEND = process.env.SYNTHORAAI_FRONTEND_URL;
const SYNTHORAAI_API_KEY = process.env.SYNTHORAAI_API_KEY;

// Axios instance with default config
const synthoraaiClient = axios.create({
  timeout: parseInt(process.env.REQUEST_TIMEOUT) * 1000 || 30000,
  headers: {
    'Authorization': `Bearer ${SYNTHORAAI_API_KEY}`,
    'User-Agent': 'SynthoraAI-VPN/1.0',
    'X-VPN-Gateway': 'true'
  }
});

/**
 * GET /api/v1/synthoraai/articles
 * Fetch articles from SynthoraAI backend with caching
 */
router.get('/articles', auth, async (req, res) => {
  try {
    const { page = 1, limit = 20, source, search } = req.query;
    const cacheKey = `articles:${page}:${limit}:${source}:${search}`;

    // Check cache first
    if (process.env.CACHE_ENABLED === 'true') {
      const cached = await cache.get(cacheKey);
      if (cached) {
        logger.info(`Cache hit for articles query: ${cacheKey}`);
        return res.json({
          ...JSON.parse(cached),
          cached: true
        });
      }
    }

    // Fetch from SynthoraAI backend
    const response = await synthoraaiClient.get(`${SYNTHORAAI_BACKEND}/api/articles`, {
      params: { page, limit, source, search }
    });

    // Cache the response
    if (process.env.CACHE_ENABLED === 'true') {
      await cache.set(cacheKey, JSON.stringify(response.data), parseInt(process.env.CACHE_TTL) || 300);
    }

    // Log access
    logger.info(`User ${req.user.username} accessed articles via VPN`, {
      userId: req.user.id,
      query: req.query
    });

    res.json({
      ...response.data,
      cached: false,
      vpn_optimized: true
    });

  } catch (error) {
    logger.error('Error fetching articles from SynthoraAI:', error);
    res.status(error.response?.status || 500).json({
      error: 'Failed to fetch articles',
      message: error.message
    });
  }
});

/**
 * GET /api/v1/synthoraai/articles/:id
 * Fetch single article with AI summary
 */
router.get('/articles/:id', auth, async (req, res) => {
  try {
    const { id } = req.params;
    const cacheKey = `article:${id}`;

    // Check cache
    if (process.env.CACHE_ENABLED === 'true') {
      const cached = await cache.get(cacheKey);
      if (cached) {
        logger.info(`Cache hit for article: ${id}`);
        return res.json({
          ...JSON.parse(cached),
          cached: true
        });
      }
    }

    // Fetch from backend
    const response = await synthoraaiClient.get(`${SYNTHORAAI_BACKEND}/api/articles/${id}`);

    // Cache the response
    if (process.env.CACHE_ENABLED === 'true') {
      await cache.set(cacheKey, JSON.stringify(response.data), parseInt(process.env.CACHE_TTL) || 300);
    }

    logger.info(`User ${req.user.username} accessed article ${id} via VPN`);

    res.json({
      ...response.data,
      cached: false,
      vpn_optimized: true
    });

  } catch (error) {
    logger.error(`Error fetching article ${req.params.id}:`, error);
    res.status(error.response?.status || 500).json({
      error: 'Failed to fetch article',
      message: error.message
    });
  }
});

/**
 * POST /api/v1/synthoraai/articles/:id/qa
 * Ask questions about an article using AI Q&A feature
 */
router.post('/articles/:id/qa', auth, async (req, res) => {
  try {
    const { id } = req.params;
    const { question } = req.body;

    if (!question) {
      return res.status(400).json({ error: 'Question is required' });
    }

    const response = await synthoraaiClient.post(
      `${SYNTHORAAI_BACKEND}/api/articles/${id}/qa`,
      { question }
    );

    logger.info(`User ${req.user.username} asked question about article ${id} via VPN`);

    res.json(response.data);

  } catch (error) {
    logger.error(`Error in article Q&A:`, error);
    res.status(error.response?.status || 500).json({
      error: 'Failed to process question',
      message: error.message
    });
  }
});

/**
 * GET /api/v1/synthoraai/articles/:id/related
 * Get related articles using vector similarity search
 */
router.get('/articles/:id/related', auth, async (req, res) => {
  try {
    const { id } = req.params;
    const { limit = 6 } = req.query;

    const response = await synthoraaiClient.get(
      `${SYNTHORAAI_BACKEND}/api/articles/${id}/related`,
      { params: { limit } }
    );

    logger.info(`User ${req.user.username} fetched related articles for ${id} via VPN`);

    res.json(response.data);

  } catch (error) {
    logger.error(`Error fetching related articles:`, error);
    res.status(error.response?.status || 500).json({
      error: 'Failed to fetch related articles',
      message: error.message
    });
  }
});

/**
 * POST /api/v1/synthoraai/articles/:id/favorite
 * Mark article as favorite
 */
router.post('/articles/:id/favorite', auth, async (req, res) => {
  try {
    const { id } = req.params;

    const response = await synthoraaiClient.post(
      `${SYNTHORAAI_BACKEND}/api/articles/${id}/favorite`,
      {},
      {
        headers: {
          'X-User-ID': req.user.id,
          'X-User-Email': req.user.email
        }
      }
    );

    logger.info(`User ${req.user.username} favorited article ${id} via VPN`);

    res.json(response.data);

  } catch (error) {
    logger.error(`Error favoriting article:`, error);
    res.status(error.response?.status || 500).json({
      error: 'Failed to favorite article',
      message: error.message
    });
  }
});

/**
 * GET /api/v1/synthoraai/newsletter/subscribe
 * Subscribe to SynthoraAI newsletter
 */
router.post('/newsletter/subscribe', auth, async (req, res) => {
  try {
    const { email } = req.body;

    if (!email) {
      return res.status(400).json({ error: 'Email is required' });
    }

    const response = await synthoraaiClient.post(
      `${process.env.SYNTHORAAI_NEWSLETTER_URL}/api/subscribe`,
      { email }
    );

    logger.info(`User ${req.user.username} subscribed to newsletter via VPN`);

    res.json(response.data);

  } catch (error) {
    logger.error(`Error subscribing to newsletter:`, error);
    res.status(error.response?.status || 500).json({
      error: 'Failed to subscribe to newsletter',
      message: error.message
    });
  }
});

/**
 * GET /api/v1/synthoraai/status
 * Check SynthoraAI services status
 */
router.get('/status', auth, async (req, res) => {
  try {
    const services = {
      backend: SYNTHORAAI_BACKEND,
      frontend: SYNTHORAAI_FRONTEND,
      crawler: process.env.SYNTHORAAI_CRAWLER_URL,
      newsletter: process.env.SYNTHORAAI_NEWSLETTER_URL
    };

    const statusChecks = await Promise.allSettled(
      Object.entries(services).map(async ([name, url]) => {
        try {
          const response = await axios.get(`${url}/health`, { timeout: 5000 });
          return {
            name,
            url,
            status: 'operational',
            responseTime: response.headers['x-response-time'] || 'N/A'
          };
        } catch (error) {
          return {
            name,
            url,
            status: 'degraded',
            error: error.message
          };
        }
      })
    );

    const results = statusChecks.map(result =>
      result.status === 'fulfilled' ? result.value : result.reason
    );

    res.json({
      overall_status: results.every(r => r.status === 'operational') ? 'healthy' : 'degraded',
      services: results,
      checked_at: new Date().toISOString()
    });

  } catch (error) {
    logger.error('Error checking SynthoraAI status:', error);
    res.status(500).json({
      error: 'Failed to check service status',
      message: error.message
    });
  }
});

/**
 * DELETE /api/v1/synthoraai/cache
 * Clear SynthoraAI cache (admin only)
 */
router.delete('/cache', auth, async (req, res) => {
  try {
    if (!req.user.isAdmin) {
      return res.status(403).json({ error: 'Admin access required' });
    }

    await cache.flushAll();

    logger.info(`User ${req.user.username} cleared SynthoraAI cache`);

    res.json({
      message: 'Cache cleared successfully',
      timestamp: new Date().toISOString()
    });

  } catch (error) {
    logger.error('Error clearing cache:', error);
    res.status(500).json({
      error: 'Failed to clear cache',
      message: error.message
    });
  }
});

module.exports = router;

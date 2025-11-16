/**
 * Redis Cache Utility
 * Provides caching for SynthoraAI API responses
 */

const redis = require('redis');
const logger = require('./logger');

let client = null;

// Initialize Redis client
const initRedis = async () => {
  if (process.env.REDIS_ENABLED !== 'true') {
    logger.info('Redis caching is disabled');
    return null;
  }

  try {
    client = redis.createClient({
      url: process.env.REDIS_URI || 'redis://localhost:6379',
      password: process.env.REDIS_PASSWORD || undefined,
      database: parseInt(process.env.REDIS_DB) || 0,
      socket: {
        reconnectStrategy: (retries) => {
          if (retries > 10) {
            logger.error('Redis reconnection failed after 10 attempts');
            return new Error('Redis reconnection failed');
          }
          return retries * 100;
        }
      }
    });

    client.on('error', (err) => {
      logger.error('Redis Client Error:', err);
    });

    client.on('connect', () => {
      logger.info('Redis client connected');
    });

    client.on('ready', () => {
      logger.info('Redis client ready');
    });

    await client.connect();

    return client;
  } catch (error) {
    logger.error('Failed to initialize Redis:', error);
    return null;
  }
};

// Get value from cache
const get = async (key) => {
  if (!client || !client.isOpen) {
    return null;
  }

  try {
    const value = await client.get(key);
    return value;
  } catch (error) {
    logger.error(`Redis GET error for key ${key}:`, error);
    return null;
  }
};

// Set value in cache
const set = async (key, value, ttl = 300) => {
  if (!client || !client.isOpen) {
    return false;
  }

  try {
    await client.set(key, value, {
      EX: ttl
    });
    return true;
  } catch (error) {
    logger.error(`Redis SET error for key ${key}:`, error);
    return false;
  }
};

// Delete value from cache
const del = async (key) => {
  if (!client || !client.isOpen) {
    return false;
  }

  try {
    await client.del(key);
    return true;
  } catch (error) {
    logger.error(`Redis DEL error for key ${key}:`, error);
    return false;
  }
};

// Flush all cache
const flushAll = async () => {
  if (!client || !client.isOpen) {
    return false;
  }

  try {
    await client.flushAll();
    logger.info('Redis cache flushed');
    return true;
  } catch (error) {
    logger.error('Redis FLUSHALL error:', error);
    return false;
  }
};

// Check if key exists
const exists = async (key) => {
  if (!client || !client.isOpen) {
    return false;
  }

  try {
    const result = await client.exists(key);
    return result === 1;
  } catch (error) {
    logger.error(`Redis EXISTS error for key ${key}:`, error);
    return false;
  }
};

// Get multiple keys
const mget = async (keys) => {
  if (!client || !client.isOpen) {
    return [];
  }

  try {
    const values = await client.mGet(keys);
    return values;
  } catch (error) {
    logger.error('Redis MGET error:', error);
    return [];
  }
};

// Set multiple keys
const mset = async (keyValuePairs, ttl = 300) => {
  if (!client || !client.isOpen) {
    return false;
  }

  try {
    const pipeline = client.multi();

    for (const [key, value] of Object.entries(keyValuePairs)) {
      pipeline.set(key, value, { EX: ttl });
    }

    await pipeline.exec();
    return true;
  } catch (error) {
    logger.error('Redis MSET error:', error);
    return false;
  }
};

// Initialize on module load
initRedis();

module.exports = {
  get,
  set,
  del,
  flushAll,
  exists,
  mget,
  mset,
  client: () => client
};

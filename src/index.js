/**
 * SynthoraAI VPN Tunnels - API Gateway & Management Server
 *
 * Main entry point for the VPN management API and SynthoraAI integration
 */

const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const compression = require('compression');
const morgan = require('morgan');
const rateLimit = require('express-rate-limit');
require('dotenv').config();

const logger = require('./utils/logger');
const connectDB = require('./config/database');
const prometheusMiddleware = require('./middleware/prometheus');
const errorHandler = require('./middleware/errorHandler');

// Import routes
const authRoutes = require('./routes/auth');
const userRoutes = require('./routes/users');
const connectionRoutes = require('./routes/connections');
const synthoraaiRoutes = require('./routes/synthoraai');
const statsRoutes = require('./routes/stats');
const healthRoutes = require('./routes/health');

const app = express();
const PORT = process.env.PORT || 8080;

// Connect to database
connectDB();

// Security middleware
app.use(helmet({
  contentSecurityPolicy: {
    directives: {
      defaultSrc: ["'self'"],
      styleSrc: ["'self'", "'unsafe-inline'"],
      scriptSrc: ["'self'"],
      imgSrc: ["'self'", "data:", "https:"],
    },
  },
  hsts: {
    maxAge: 31536000,
    includeSubDomains: true,
    preload: true
  }
}));

// CORS configuration
const corsOptions = {
  origin: process.env.ALLOWED_ORIGINS?.split(',') || ['http://localhost:3000'],
  credentials: true,
  optionsSuccessStatus: 200
};
app.use(cors(corsOptions));

// Body parsing middleware
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true, limit: '10mb' }));

// Compression middleware
app.use(compression());

// Logging middleware
if (process.env.NODE_ENV !== 'test') {
  app.use(morgan('combined', { stream: logger.stream }));
}

// Rate limiting
const limiter = rateLimit({
  windowMs: 60 * 1000, // 1 minute
  max: parseInt(process.env.RATE_LIMIT_PER_MINUTE) || 1000,
  message: 'Too many requests from this IP, please try again later.',
  standardHeaders: true,
  legacyHeaders: false,
});
app.use('/api/', limiter);

// Prometheus metrics
app.use(prometheusMiddleware);

// API Routes
app.use('/api/v1/auth', authRoutes);
app.use('/api/v1/users', userRoutes);
app.use('/api/v1/connections', connectionRoutes);
app.use('/api/v1/synthoraai', synthoraaiRoutes);
app.use('/api/v1/stats', statsRoutes);
app.use('/health', healthRoutes);
app.use('/metrics', require('./routes/metrics'));

// Root endpoint
app.get('/', (req, res) => {
  res.json({
    service: 'SynthoraAI VPN Tunnels API',
    version: '1.0.0',
    status: 'operational',
    endpoints: {
      health: '/health',
      metrics: '/metrics',
      api: '/api/v1',
      documentation: '/api/v1/docs'
    },
    vpn_protocols: {
      openvpn: {
        status: process.env.OPENVPN_ENABLED === 'true' ? 'enabled' : 'disabled',
        port: process.env.OPENVPN_PORT || 1194
      },
      wireguard: {
        status: process.env.WIREGUARD_ENABLED === 'true' ? 'enabled' : 'disabled',
        port: process.env.WIREGUARD_PORT || 51820
      },
      ipsec: {
        status: process.env.IPSEC_ENABLED === 'true' ? 'enabled' : 'disabled',
        ports: [500, 4500]
      }
    },
    synthoraai_integration: {
      backend: process.env.SYNTHORAAI_BACKEND_URL,
      frontend: process.env.SYNTHORAAI_FRONTEND_URL,
      status: 'connected'
    }
  });
});

// Error handling middleware (must be last)
app.use(errorHandler);

// 404 handler
app.use((req, res) => {
  res.status(404).json({
    error: 'Not Found',
    message: `Route ${req.method} ${req.url} not found`,
    availableEndpoints: ['/api/v1', '/health', '/metrics']
  });
});

// Graceful shutdown
process.on('SIGTERM', () => {
  logger.info('SIGTERM signal received: closing HTTP server');
  server.close(() => {
    logger.info('HTTP server closed');
    process.exit(0);
  });
});

process.on('SIGINT', () => {
  logger.info('SIGINT signal received: closing HTTP server');
  server.close(() => {
    logger.info('HTTP server closed');
    process.exit(0);
  });
});

// Start server
const server = app.listen(PORT, '0.0.0.0', () => {
  logger.info(`SynthoraAI VPN API Gateway running on port ${PORT}`);
  logger.info(`Environment: ${process.env.NODE_ENV || 'development'}`);
  logger.info(`Health check: http://localhost:${PORT}/health`);
  logger.info(`Metrics: http://localhost:${PORT}/metrics`);
});

module.exports = app;

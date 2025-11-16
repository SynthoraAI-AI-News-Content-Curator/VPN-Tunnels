/**
 * Prometheus Metrics Middleware
 */

const client = require('prom-client');

// Create a Registry
const register = new client.Registry();

// Add default metrics
client.collectDefaultMetrics({ register });

// Custom metrics
const httpRequestDuration = new client.Histogram({
  name: 'http_request_duration_seconds',
  help: 'Duration of HTTP requests in seconds',
  labelNames: ['method', 'route', 'status_code'],
  buckets: [0.001, 0.005, 0.01, 0.05, 0.1, 0.5, 1, 5]
});

const httpRequestTotal = new client.Counter({
  name: 'http_requests_total',
  help: 'Total number of HTTP requests',
  labelNames: ['method', 'route', 'status_code']
});

const activeConnections = new client.Gauge({
  name: 'vpn_active_connections',
  help: 'Number of active VPN connections',
  labelNames: ['protocol']
});

const dataTransferred = new client.Counter({
  name: 'vpn_data_transferred_bytes',
  help: 'Total bytes transferred through VPN',
  labelNames: ['protocol', 'direction']
});

const authenticationAttempts = new client.Counter({
  name: 'vpn_authentication_attempts_total',
  help: 'Total authentication attempts',
  labelNames: ['protocol', 'status']
});

// Register metrics
register.registerMetric(httpRequestDuration);
register.registerMetric(httpRequestTotal);
register.registerMetric(activeConnections);
register.registerMetric(dataTransferred);
register.registerMetric(authenticationAttempts);

// Middleware
module.exports = (req, res, next) => {
  const start = Date.now();

  res.on('finish', () => {
    const duration = (Date.now() - start) / 1000;
    const route = req.route?.path || req.path;

    httpRequestDuration.labels(req.method, route, res.statusCode).observe(duration);
    httpRequestTotal.labels(req.method, route, res.statusCode).inc();
  });

  next();
};

module.exports.register = register;
module.exports.metrics = {
  httpRequestDuration,
  httpRequestTotal,
  activeConnections,
  dataTransferred,
  authenticationAttempts
};

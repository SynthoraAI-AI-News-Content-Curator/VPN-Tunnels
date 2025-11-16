/**
 * VPN Connection Management Routes
 */

const express = require('express');
const router = express.Router();
const auth = require('../middleware/auth');

// Placeholder - implement with actual VPN management
router.get('/', auth, (req, res) => {
  res.json({ message: 'Connection routes - coming soon' });
});

module.exports = router;

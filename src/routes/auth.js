/**
 * Authentication Routes
 * Handles user login, registration, and token management
 */

const express = require('express');
const router = express.Router();
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const speakeasy = require('speakeasy');
const QRCode = require('qrcode');
const logger = require('../utils/logger');

const JWT_SECRET = process.env.JWT_SECRET || 'change_this_secret_in_production';
const JWT_EXPIRES_IN = process.env.JWT_EXPIRES_IN || '24h';

// Mock user database (replace with actual database in production)
const users = new Map();

/**
 * POST /api/v1/auth/register
 * Register a new user
 */
router.post('/register', async (req, res) => {
  try {
    const { username, email, password } = req.body;

    // Validation
    if (!username || !email || !password) {
      return res.status(400).json({
        error: 'Missing required fields',
        message: 'Username, email, and password are required'
      });
    }

    // Check if user exists
    if (users.has(email)) {
      return res.status(409).json({
        error: 'User already exists',
        message: 'Email is already registered'
      });
    }

    // Hash password
    const hashedPassword = await bcrypt.hash(password, 10);

    // Generate MFA secret
    const mfaSecret = speakeasy.generateSecret({
      name: `SynthoraAI VPN (${email})`,
      issuer: 'SynthoraAI'
    });

    // Create user
    const user = {
      id: Date.now().toString(),
      username,
      email,
      password: hashedPassword,
      mfaSecret: mfaSecret.base32,
      mfaEnabled: false,
      isAdmin: false,
      createdAt: new Date()
    };

    users.set(email, user);

    // Generate QR code for MFA setup
    const qrCodeUrl = await QRCode.toDataURL(mfaSecret.otpauth_url);

    logger.audit('User Registered', { userId: user.id, username, email });

    res.status(201).json({
      message: 'User registered successfully',
      user: {
        id: user.id,
        username: user.username,
        email: user.email
      },
      mfa: {
        secret: mfaSecret.base32,
        qrCode: qrCodeUrl
      }
    });

  } catch (error) {
    logger.error('Registration error:', error);
    res.status(500).json({
      error: 'Registration failed',
      message: error.message
    });
  }
});

/**
 * POST /api/v1/auth/login
 * Login and receive JWT token
 */
router.post('/login', async (req, res) => {
  try {
    const { email, password, mfaToken } = req.body;

    if (!email || !password) {
      return res.status(400).json({
        error: 'Missing credentials',
        message: 'Email and password are required'
      });
    }

    // Find user
    const user = users.get(email);
    if (!user) {
      logger.security('Failed login attempt - user not found', { email });
      return res.status(401).json({
        error: 'Invalid credentials',
        message: 'Email or password is incorrect'
      });
    }

    // Verify password
    const validPassword = await bcrypt.compare(password, user.password);
    if (!validPassword) {
      logger.security('Failed login attempt - invalid password', { email });
      return res.status(401).json({
        error: 'Invalid credentials',
        message: 'Email or password is incorrect'
      });
    }

    // Check MFA if enabled
    if (user.mfaEnabled) {
      if (!mfaToken) {
        return res.status(401).json({
          error: 'MFA required',
          message: 'Please provide your MFA token'
        });
      }

      const verified = speakeasy.totp.verify({
        secret: user.mfaSecret,
        encoding: 'base32',
        token: mfaToken,
        window: 2
      });

      if (!verified) {
        logger.security('Failed MFA verification', { email });
        return res.status(401).json({
          error: 'Invalid MFA token',
          message: 'The provided MFA token is incorrect'
        });
      }
    }

    // Generate JWT
    const token = jwt.sign(
      {
        id: user.id,
        username: user.username,
        email: user.email,
        isAdmin: user.isAdmin
      },
      JWT_SECRET,
      { expiresIn: JWT_EXPIRES_IN }
    );

    logger.audit('User Login', { userId: user.id, username: user.username });

    res.json({
      message: 'Login successful',
      token,
      user: {
        id: user.id,
        username: user.username,
        email: user.email,
        isAdmin: user.isAdmin
      }
    });

  } catch (error) {
    logger.error('Login error:', error);
    res.status(500).json({
      error: 'Login failed',
      message: error.message
    });
  }
});

/**
 * POST /api/v1/auth/enable-mfa
 * Enable MFA for user
 */
router.post('/enable-mfa', async (req, res) => {
  try {
    const { email, mfaToken } = req.body;

    const user = users.get(email);
    if (!user) {
      return res.status(404).json({
        error: 'User not found'
      });
    }

    // Verify MFA token
    const verified = speakeasy.totp.verify({
      secret: user.mfaSecret,
      encoding: 'base32',
      token: mfaToken,
      window: 2
    });

    if (!verified) {
      return res.status(400).json({
        error: 'Invalid MFA token',
        message: 'Please scan the QR code and enter a valid token'
      });
    }

    user.mfaEnabled = true;
    users.set(email, user);

    logger.audit('MFA Enabled', { userId: user.id, username: user.username });

    res.json({
      message: 'MFA enabled successfully'
    });

  } catch (error) {
    logger.error('MFA enable error:', error);
    res.status(500).json({
      error: 'Failed to enable MFA',
      message: error.message
    });
  }
});

module.exports = router;

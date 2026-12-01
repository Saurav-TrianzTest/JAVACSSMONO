/**
 * critters.config.js
 *
 * Critters critical-CSS extraction configuration for EKS SSR pods.
 * Remediation for cz-css-1008: Critical CSS Not Extracted for Container SSR.
 *
 * Critters inlines above-fold critical CSS directly into the SSR HTML <head>
 * and defers the full stylesheet load, eliminating render-blocking stylesheet
 * requests and improving First Contentful Paint (FCP) from Kubernetes SSR pods.
 *
 * Usage (integrate into your SSR build step, e.g. webpack, Vite, or custom Node script):
 *
 *   const Critters = require('critters');
 *   const critters = new Critters(require('./critters.config'));
 *   const inlinedHtml = await critters.process(ssrHtml);
 *
 * Install dependency:
 *   npm install --save-dev critters
 */

module.exports = {
  /**
   * Path to the directory containing the built static assets.
   * Critters resolves stylesheet hrefs relative to this path.
   */
  path: './dist',

  /**
   * Public URL prefix used in stylesheet <link> hrefs.
   * Adjust to match your CDN or static-asset base URL.
   */
  publicPath: '/',

  /**
   * Strategy for handling non-critical (below-fold) stylesheets after inlining.
   * 'swap'  — adds media="print" onload trick to defer full stylesheet load
   *           without blocking rendering (recommended for SSR containers).
   */
  preload: 'swap',

  /**
   * Inline fonts referenced by critical CSS rules.
   * Set to false if fonts are served from a CDN with proper cache headers.
   */
  inlineFonts: false,

  /**
   * Prune source <link> tags for stylesheets that have been fully inlined.
   * Keeps the HTML lean when all rules fit within the critical budget.
   */
  pruneSource: false,

  /**
   * Reduce inline <style> bloat by merging identical at-rules.
   */
  mergeStylesheets: true,

  /**
   * Additional stylesheets to treat as critical-CSS sources.
   * Maps to assets/styles/critical-unextracted.css (cz-css-1008 target file).
   */
  additionalStylesheets: [
    'assets/styles/critical-unextracted.css'
  ],

  /**
   * Log level for Critters output during the build.
   * Use 'info' in CI/CD pipelines; 'silent' in production builds.
   */
  logLevel: 'info'
};

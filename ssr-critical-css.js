#!/usr/bin/env node
/**
 * ssr-critical-css.js
 *
 * SSR build helper — integrates Critters critical-CSS extraction into the
 * EKS SSR pod build pipeline (remediation for cz-css-1008).
 *
 * This script:
 *  1. Reads each SSR-rendered HTML file from the dist directory.
 *  2. Passes it through Critters, which:
 *       a. Identifies above-fold CSS rules used by the page.
 *       b. Inlines those rules in a <style> tag inside <head>.
 *       c. Defers the full external stylesheet load via the 'swap' strategy.
 *  3. Writes the optimised HTML back to dist, ready for serving from EKS pods.
 *
 * Install:
 *   npm install --save-dev critters glob
 *
 * Run (add to package.json "scripts"):
 *   "build:ssr-css": "node ssr-critical-css.js"
 */

'use strict';

const Critters = require('critters');
const fs        = require('fs');
const path      = require('path');
const { glob }  = require('glob');

const crittersConfig = require('./critters.config');

(async () => {
  const critters = new Critters(crittersConfig);

  // Resolve all SSR-rendered HTML files produced by the build step.
  const distDir   = path.resolve(__dirname, 'dist');
  const htmlFiles = await glob('**/*.html', { cwd: distDir, absolute: true });

  if (htmlFiles.length === 0) {
    console.warn('[ssr-critical-css] No HTML files found in dist/. Skipping.');
    process.exit(0);
  }

  let processed = 0;
  let failed    = 0;

  for (const htmlFile of htmlFiles) {
    try {
      const original = fs.readFileSync(htmlFile, 'utf8');
      const inlined  = await critters.process(original);
      fs.writeFileSync(htmlFile, inlined, 'utf8');
      console.info(`[ssr-critical-css] ✔ Inlined critical CSS → ${path.relative(distDir, htmlFile)}`);
      processed++;
    } catch (err) {
      console.error(`[ssr-critical-css] ✘ Failed to process ${htmlFile}: ${err.message}`);
      failed++;
    }
  }

  console.info(`\n[ssr-critical-css] Done. Processed: ${processed}, Failed: ${failed}`);
  if (failed > 0) process.exit(1);
})();

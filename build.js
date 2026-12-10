// "Build" step: copies the app into dist/ so the workflow has a dist/ folder to pack.
const fs = require('node:fs');
fs.mkdirSync('dist', { recursive: true });
fs.copyFileSync('src.js', 'dist/index.js');
console.log('built dist/index.js');

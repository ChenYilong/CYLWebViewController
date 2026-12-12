/*
 * Generates a Qiniu upload token.
 * The keys are read from the environment and are never stored in the repository:
 *   QINIU_ACCESS_KEY=... QINIU_SECRET_KEY=... QINIU_BUCKET=... npm run qtoken
 * https://developer.qiniu.com/kodo/sdk/1289/nodejs
 */
var qiniu = require('qiniu');
var accessKey = process.env.QINIU_ACCESS_KEY;
var secretKey = process.env.QINIU_SECRET_KEY;
var bucket = process.env.QINIU_BUCKET;
if (!accessKey || !secretKey || !bucket) {
  console.error('Set QINIU_ACCESS_KEY, QINIU_SECRET_KEY and QINIU_BUCKET first.');
  process.exit(1);
}
var mac = new qiniu.auth.digest.Mac(accessKey, secretKey);
var putPolicy = new qiniu.rs.PutPolicy({ scope: bucket });
console.log(putPolicy.uploadToken(mac));

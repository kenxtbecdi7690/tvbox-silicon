/*!
 * @name 测试音源
 * @description For the tests
 * @version v1.2.3
 * @author Yingxia
 * @homepage https://example.com/lx
 */
const { EVENT_NAMES, request, on, send, utils, env, version, currentScriptInfo } = globalThis.lx
var calls = 0
const failing = url => new Promise((resolve, reject) => request(url, { timeout: 2000 }, (err, resp) => err ? reject(err) : resolve(resp)))
on(EVENT_NAMES.request, async ({ source, action, info }) => {
  calls++
  if (action !== 'musicUrl') throw new Error('action')
  const { musicInfo, type } = info
  if (musicInfo.songmid === 'offline') { await failing('http://127.0.0.1:1/url'); return 'unreachable' }
  if (musicInfo.songmid === 'bad') return 'ftp://example.com/a.mp3'
  const key = utils.crypto.md5(musicInfo.songmid)
  const aes = utils.buffer.bufToString(utils.crypto.aesEncrypt(utils.buffer.from('abc'), 'aes-128-ecb', '0123456789abcdef', ''), 'hex')
  const random = utils.crypto.randomBytes(8).length
  const zipped = await utils.zlib.inflate(await utils.zlib.deflate('zlib'))
  return `https://audio.example/${source}/${musicInfo.songmid}.${type}?name=${encodeURIComponent(musicInfo.name)}&singer=${encodeURIComponent(musicInfo.singer)}&c=${musicInfo.copyrightId || ''}&k=${key}&aes=${aes}&r=${random}&z=${zipped.toString()}&n=${encodeURIComponent(currentScriptInfo.name)}&v=${version}&e=${env}&calls=${calls}`
})
setTimeout(() => send(EVENT_NAMES.inited, {
  openDevTools: false,
  sources: {
    tx: { name: 'QQ', type: 'music', actions: ['musicUrl'], qualitys: ['128k', '320k', 'flac'] },
    mg: { name: 'Migu', type: 'music', actions: ['musicUrl'], qualitys: ['128k', '320k'] },
    kg: { name: 'Kugou', type: 'music', actions: ['musicUrl'], qualitys: ['128k'] },
    wy: { name: 'NetEase', type: 'lyric', actions: ['lyric'], qualitys: [] },
  },
}), 5)
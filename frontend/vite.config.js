import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

export default defineConfig({
  plugins: [vue()],
  test: {
    environment: 'jsdom'
  },
  server: {
    port: 5173,
    proxy: {
      // 开发环境代理：/api → http://localhost:8080（DOC-002 §2）
      '/api': {
        target: 'http://localhost:8080',
        changeOrigin: true
      }
    }
  }
})

import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

export default defineConfig({
  plugins: [vue()],
  build: {
    rollupOptions: {
      output: {
        manualChunks(id) {
          const path = id.replaceAll('\\', '/')
          if (path.includes('node_modules/zrender')) return 'zrender'
          if (path.includes('node_modules/echarts/lib/chart')) return 'echarts-charts'
          if (path.includes('node_modules/echarts')) return 'echarts-core'
          if (path.includes('node_modules/vue') || path.includes('node_modules/pinia')) return 'vue-vendor'
        }
      }
    }
  },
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

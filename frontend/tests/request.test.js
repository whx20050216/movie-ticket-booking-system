import { beforeEach, describe, expect, it } from 'vitest'
import { createPinia, setActivePinia } from 'pinia'
import request from '../src/utils/request'

describe('request', () => {
  beforeEach(() => {
    setActivePinia(createPinia())
    sessionStorage.clear()
  })

  it('preserves business error code and data', async () => {
    request.defaults.adapter = async (config) => ({
      data: { code: 409, msg: '座位已被锁定', data: { scheduleId: 8 } },
      status: 200,
      statusText: 'OK',
      headers: {},
      config
    })

    await expect(request.get('/orders')).rejects.toMatchObject({
      code: 409,
      message: '座位已被锁定',
      data: { scheduleId: 8 }
    })
  })
})

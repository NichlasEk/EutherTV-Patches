/* Sound-module extension for the pinned shareware engine. All sends run on
 * Doom's main task. Keep arrival order while the Samsung mailbox is busy. */
#include <stdint.h>
#include <string.h>

extern int original_start(void *sfx, int channel, int volume, int separation);
extern int mailbox_ready(void);
extern void trace_send(const unsigned char *packet);
extern void et_board_send(const unsigned char *packet);
extern void (*et_melody_sender)(const unsigned char *);
extern void *heap_claim;

enum { PISTOL = 1, DOOR, ITEM, QUEUE_SIZE = 8 };
static unsigned char queue[QUEUE_SIZE];
static unsigned head;
extern unsigned sound_count;  /* v37 pending-sound word in the game loop */

void sound_flush(void)
{
    if (!sound_count || !mailbox_ready()) return;
    unsigned char packet[16] = {0, 7, 0x7e, 1, queue[head]};
    if (packet[4] == PISTOL) trace_send(packet);
    else et_board_send(packet);
    head = (head + 1) % QUEUE_SIZE;
    --sound_count;
}

void sound_queue(const unsigned char *packet)
{
    if (sound_count < QUEUE_SIZE) {
        queue[(head + sound_count) % QUEUE_SIZE] = packet[4];
        ++sound_count;
    }
    sound_flush();
}

void sound_init(const unsigned char *keys)
{
    head = sound_count = 0;
    /* The MCU uses the padding between the two known private scanout slots. */
    uintptr_t first = (uintptr_t)heap_claim + 0x180000;
    if (first == 0x82bf18f0)
        *(volatile unsigned char *)(first + 128000 + 0x64) = 0;
    et_board_send(keys);
}

int sound_start(void *sfx, int channel, int volume, int separation)
{
    int result = original_start(sfx, channel, volume, separation);
    if (result < 0 || volume <= 0 || !et_melody_sender) return result;
    /* In this engine sfxinfo begins with a tag pointer and a 9-byte name. */
    const char *name = (const char *)sfx + sizeof(void *);
    unsigned char packet[16] = {0, 7, 0x7e, 1};
    if (!strcmp(name, "doropn"))
        packet[4] = DOOR;
    else if (!strcmp(name, "itemup"))
        packet[4] = ITEM;
    else
        return result;  /* original_start already handles an actual pistol shot */
    et_melody_sender(packet);
    return result;
}

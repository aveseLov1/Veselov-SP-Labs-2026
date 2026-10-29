#include <stdio.h>
#include <stdint.h>
#include <stddef.h>

/* Функции из ассемблерного файла */

extern int32_t* create_array(size_t n);

extern void fill_random(int32_t* arr, size_t n);

extern size_t count_primes(const int32_t* arr, size_t n);

extern int32_t* get_odd_numbers(
    const int32_t* arr,
    size_t n,
    size_t* out_count
);

extern size_t count_even(const int32_t* arr, size_t n);

extern void free_array(int32_t* arr, size_t n);


int main(void)
{
    size_t n;

    printf("====================================\n");
    printf("       ARRAY PROGRAM (VARIANT 12)\n");
    printf("====================================\n");

    printf("Enter array size: ");

    if (scanf("%zu", &n) != 1 || n == 0 ||
        n > 1000000) {
        printf("Invalid array size!\n");
        return 1;
    }

    /* Создание массива */

    int32_t* arr = create_array(n);

    if (arr == NULL) {
        printf("Memory allocation error!\n");
        return 1;
    }

    /* Заполнение случайными числами */

    fill_random(arr, n);

    printf("\nOriginal array:\n");

    for (size_t i = 0; i < n; i++) {
        printf("%5d", arr[i]);

        if ((i + 1) % 10 == 0)
            printf("\n");
    }

    printf("\n\n");

    /* Подсчёт простых чисел */

    size_t primes = count_primes(arr, n);

    printf("Prime numbers: %zu\n", primes);

    /* Получение массива нечётных чисел */

    size_t odd_count = 0;

    int32_t* odd = get_odd_numbers(
        arr, n, &odd_count
    );

    if (odd == NULL) {
        printf("Odd array allocation error!\n");
        free_array(arr, n);
        return 1;
    }

    printf("\nOdd numbers:\n");

    if (odd_count == 0) {
        printf("No odd numbers.\n");
    } else {
        for (size_t i = 0; i < odd_count; i++) {
            printf("%5d", odd[i]);

            if ((i + 1) % 10 == 0)
                printf("\n");
        }
        printf("\n");
    }

    /* Подсчёт чётных чисел */

    size_t even = count_even(arr, n);

    printf("\nEven numbers: %zu\n", even);

    printf("\n====================================\n");
    printf("             PROGRAM END\n");
    printf("====================================\n");

    /* Освобождение памяти */

    free_array(odd, n);
    free_array(arr, n);

    return 0;
}
